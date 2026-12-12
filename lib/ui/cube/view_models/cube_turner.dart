import 'dart:async';
import 'dart:math' as math;

import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/cube_drag.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Turns the cube: which way it rests ([orientation]) and how it moves
/// between faces. Owned by `CubeViewModel`, which decides what a landing
/// means.
///
/// While a finger drags, the cube turns with it ([turn]). On release one
/// [AnimationController] springs the turn on to the next face or back to
/// rest, then, on landing, squashes the cube ([squashScale]), ticks the
/// [Haptics] and calls [_onLand]. A turn that springs back calls
/// [_onReturn]. When a session finishes it [hop]s the cube ([hopHeight],
/// [finishProgress]). How it all moves comes from [CubeMotion].
class CubeTurner extends ChangeNotifier {
  /// Creates a turner at rest in [CubeOrientation.initial].
  new({
    required this._haptics,
    required this.motion,
    required this._onLand,
    required this._onReturn,
  }) {
    _controller = AnimationController.unbounded(vsync: const _Vsync())
      ..addListener(_onTick);
  }

  final Haptics _haptics;

  /// Called with the face in front each time the cube lands.
  final void Function(FaceSlot) _onLand;

  /// Called when a drag ends without flipping.
  final VoidCallback _onReturn;
  final _landed = StreamController<FaceSlot>.broadcast();

  /// Drives the snap (turn progress), then the squash (0 to 1), or a hop
  /// (0 to 1).
  late final AnimationController _controller;

  CubeOrientation _orientation = CubeOrientation.initial;
  CubeTurn _turn = CubeGestureRules.rest;

  /// The drag in progress, or null when no finger is turning the cube.
  CubeDrag? _drag;
  _Phase _phase = _Phase.idle;
  FlipDirection? _snapDirection;
  FlipAxis? _landedAxis;
  final _finishProgress = ValueNotifier<double>(1);
  bool _disposed = false;

  /// How the cube moves: snaps, squashes and hops from now on use it.
  CubeMotion motion;

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _orientation;

  /// The way and how far the cube is turned from [orientation] right now.
  CubeTurn get turn => _turn;

  /// Whether the cube is snapping, squashing or hopping.
  bool get isMoving => _phase != _Phase.idle;

  /// Whether the cube is at rest with no finger on it.
  bool get isIdle => !isMoving && _drag == null;

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _landed.stream;

  /// How much to scale the cube's width and height: 1 at rest; while it
  /// lands it squashes along the flip and stretches across it.
  ({double x, double y}) get squashScale {
    if (_phase != _Phase.squashing) return (x: 1, y: 1);
    final amount = math.sin(_controller.value * math.pi) * motion.squash;
    return _landedAxis == FlipAxis.horizontal
        ? (x: 1 - amount, y: 1 + amount)
        : (x: 1 + amount, y: 1 - amount);
  }

  /// How far the cube is lifted off its rest, as a fraction of its edge: 0
  /// at rest, rising to [CubeMotion.hop] and back down during a [hop].
  double get hopHeight => _phase == _Phase.hopping
      ? math.sin(_controller.value * math.pi) * motion.hop
      : 0;

  /// How far through the last [hop] the cube is, 0 to 1: 1 once it is
  /// over. Changes every frame of a hop.
  ValueListenable<double> get finishProgress => _finishProgress;

  /// Hops the cube up and back down over [CubeMotion.finishDuration], taking
  /// no swipes meanwhile. Skips straight to the end if the cube is moving or
  /// a finger is on it.
  Future<void> hop() async {
    if (_disposed) return;
    if (!isIdle) {
      _finishProgress.value = 1;
      return;
    }
    _phase = _Phase.hopping;
    _finishProgress.value = 0;
    try {
      _controller.value = 0;
      await _controller.animateTo(1, duration: motion.finishDuration).orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (!_disposed) {
        _phase = _Phase.idle;
        _finishProgress.value = 1;
        notifyListeners();
      }
    }
  }

  /// A finger touched down on a cube of edge [cubeSize]: returns whether
  /// the drag is taken, false while the cube is moving.
  bool startDrag({required double cubeSize}) {
    if (isMoving) return false;
    _drag = CubeDrag(cubeSize: cubeSize);
    _setTurn(CubeGestureRules.rest);
    return true;
  }

  /// The finger moved by [delta] logical px (y grows downward).
  ///
  /// Once the finger has moved [CubeGestureRules.directionLockDistance] from
  /// where it touched down, the drag locks to the dominant axis and the cube
  /// turns with the finger along it; movement across that axis is ignored.
  void dragBy(Offset delta) {
    if (_drag case final drag?) _setTurn(drag.moveBy(delta));
  }

  /// The finger lifted, moving at [velocity] logical px per second: flips
  /// if the drag passed [CubeGestureRules.flipProgress] or was flung toward
  /// its direction, otherwise springs back to rest.
  void endDrag(Offset velocity) {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    final (:direction, :progress) = _turn;
    final axis = drag.axis;
    if (axis == null || direction == null) return _returnToRest();
    final speed = direction.towards(CubeGestureRules.alongAxis(axis, velocity));
    final flips = CubeGestureRules.shouldFlip(
      progress: progress,
      velocity: speed,
    );
    unawaited(
      _snap(
        direction,
        from: progress,
        to: flips ? 1 : 0,
        velocity: CubeGestureRules.snapVelocity(speed, cubeSize: drag.cubeSize),
      ),
    );
  }

  /// The drag was taken over by another gesture or the system: the cube
  /// returns to rest without flipping.
  void cancelDrag() {
    if (_drag == null) return;
    _drag = null;
    _returnToRest();
  }

  /// Snaps the cube a quarter-turn in [direction] and lands on the new face.
  Future<void> flip(FlipDirection direction) =>
      _snap(direction, from: 0, to: 1);

  /// Rolls the cube by itself until [slot] is in front, with the same
  /// animation as a flip. Only the final turn lands: those before it
  /// neither squash, tick nor call back. Gives up if the cube is moving or
  /// a finger is on it.
  Future<void> rollTo(FaceSlot slot) async {
    final flips = _orientation.flipsToFront(slot);
    for (final (i, direction) in flips.indexed) {
      if (_disposed || !isIdle) return;
      await _snap(direction, from: 0, to: 1, passing: i < flips.length - 1);
    }
  }

  /// Springs the turn toward [direction] from [from] to [to] (0 rest, 1 the
  /// next face) starting at [velocity] quarter-turns per second; on reaching
  /// the next face, lands and squashes, unless [passing] through it.
  Future<void> _snap(
    FlipDirection direction, {
    required double from,
    required double to,
    double velocity = 0,
    bool passing = false,
  }) async {
    _phase = _Phase.snapping;
    _snapDirection = direction;
    try {
      _controller.value = from;
      await _controller
          .animateWith(motion.snap(from: from, to: to, velocity: velocity))
          .orCancel;
      if (to == 0) return _onReturn();
      _orientation = _orientation.flip(direction);
      _turn = CubeGestureRules.rest;
      if (passing) return;
      _land(direction.axis);
      _phase = _Phase.squashing;
      _controller.value = 0;
      await _controller.animateTo(1, duration: motion.squashDuration).orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (!_disposed) {
        _phase = _Phase.idle;
        _setTurn(CubeGestureRules.rest);
        notifyListeners();
      }
    }
  }

  void _land(FlipAxis axis) {
    _landedAxis = axis;
    notifyListeners();
    _landed.add(_orientation.activeFace);
    unawaited(_haptics.lightTick());
    _onLand(_orientation.activeFace);
  }

  void _returnToRest() {
    _setTurn(CubeGestureRules.rest);
    _onReturn();
  }

  void _onTick() {
    switch (_phase) {
      case _Phase.snapping:
        _setTurn((direction: _snapDirection, progress: _controller.value));
      case _Phase.squashing:
        notifyListeners();
      case _Phase.hopping:
        _finishProgress.value = _controller.value;
        notifyListeners();
      case _Phase.idle:
        break;
    }
  }

  void _setTurn(CubeTurn turn) {
    if (turn == _turn) return;
    _turn = turn;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.dispose();
    _finishProgress.dispose();
    unawaited(_landed.close());
    super.dispose();
  }
}

enum _Phase { idle, snapping, squashing, hopping }

/// Ticks the turner's animation from the scheduler. The turner has no
/// widget, so its ticker is not muted by `TickerMode`.
final class _Vsync implements TickerProvider {
  const new();

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}
