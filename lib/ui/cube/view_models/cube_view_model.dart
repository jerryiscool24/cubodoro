import 'dart:async';
import 'dart:math' as math;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The hub of the cube screen: the only thing the cube widgets talk to.
///
/// Owns the committed [orientation] and the drag in progress, and combines
/// the faces from [FacesRepository] with the cube maths. The active face is
/// always derived from [orientation], never stored.
///
/// While a finger drags, the cube turns with it ([dragDirection],
/// [dragProgress]). On release one [AnimationController] springs the turn on
/// to the next face or back to rest, then, on landing, squashes the cube
/// ([squashScale]) and ticks the [Haptics]. Input is ignored until both
/// finish ([acceptsInput]). How it all moves comes from [CubeMotion].
class CubeViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading the faces.
  new({
    required this._facesRepository,
    required this._haptics,
    this._motion = CubeMotion.standard,
  }) {
    _controller = AnimationController.unbounded(vsync: const _Vsync())
      ..addListener(_onTick);
    unawaited(_loadFaces());
  }

  final FacesRepository _facesRepository;
  final Haptics _haptics;
  final CubeMotion _motion;
  final _landed = StreamController<FaceSlot>.broadcast();

  /// Drives the snap (turn progress) and then the squash (0 to 1).
  late final AnimationController _controller;

  CubeOrientation _orientation = CubeOrientation.initial;
  Map<FaceSlot, Face> _faces = _bySlot(Face.defaults);
  double _cubeSize = 1;
  Offset _travel = Offset.zero;
  FlipAxis? _axis;
  CubeTurn _turn = CubeGestureRules.rest;
  bool _dragging = false;
  _Phase _phase = _Phase.idle;
  FlipDirection? _snapDirection;
  FlipAxis? _landedAxis;
  bool _disposed = false;

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _orientation;

  /// The face toward the viewer: the selected face.
  FaceSlot get activeFace => _orientation.activeFace;

  /// The duration face in [slot], or null for the Clock face.
  Face? faceIn(FaceSlot slot) => _faces[slot];

  /// Clockwise quarter-turns that make [slot]'s content read upright.
  int uprightQuarterTurns(FaceSlot slot) =>
      _orientation.uprightQuarterTurns(slot);

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _landed.stream;

  /// The way the drag in progress is turning the cube, or null before the
  /// finger has moved far enough to lock to an axis.
  FlipDirection? get dragDirection => _turn.direction;

  /// How far the drag in progress has turned the cube toward
  /// [dragDirection], as a fraction of a quarter-turn: 0 at rest, capped at 1
  /// while dragging. During the snap it springs a little past its target.
  double get dragProgress => _turn.progress;

  /// Whether the cube takes swipes: false while it snaps and squashes.
  bool get acceptsInput => _phase == _Phase.idle;

  /// How much to scale the cube's width and height: 1 at rest; while it
  /// lands it squashes along the flip and stretches across it.
  ({double x, double y}) get squashScale {
    if (_phase != _Phase.squashing) return (x: 1, y: 1);
    final amount = math.sin(_controller.value * math.pi) * _motion.squash;
    return _landedAxis == FlipAxis.horizontal
        ? (x: 1 - amount, y: 1 + amount)
        : (x: 1 + amount, y: 1 - amount);
  }

  /// A finger touched down on a cube of edge [cubeSize] logical px. Ignored,
  /// along with the rest of that drag, while the cube is snapping.
  void dragStart({required double cubeSize}) {
    if (!acceptsInput) return;
    _dragging = true;
    _cubeSize = cubeSize;
    _travel = Offset.zero;
    _axis = null;
    _setTurn(CubeGestureRules.rest);
  }

  /// The finger moved by [delta] logical px (y grows downward).
  ///
  /// Once the finger has moved [CubeGestureRules.directionLockDistance] from
  /// where it touched down, the drag locks to the dominant axis and the cube
  /// turns with the finger along it; movement across that axis is ignored.
  void dragUpdate(Offset delta) {
    if (!_dragging) return;
    _travel += delta;
    _axis ??= CubeGestureRules.lockAxis(_travel);
    _setTurn(CubeGestureRules.turnFor(_axis, _travel, cubeSize: _cubeSize));
  }

  /// The finger lifted, moving at [velocity] logical px per second: flips
  /// if the drag passed [CubeGestureRules.flipProgress] or was flung toward
  /// its direction, otherwise springs back to rest.
  void dragEnd(Offset velocity) {
    if (!_dragging) return;
    _dragging = false;
    final turn = _turn;
    final axis = _axis;
    _axis = null;
    final direction = turn.direction;
    if (axis == null || direction == null) {
      _setTurn(CubeGestureRules.rest);
      return;
    }
    final speed = direction.towards(CubeGestureRules.alongAxis(axis, velocity));
    final flips = CubeGestureRules.shouldFlip(
      progress: turn.progress,
      velocity: speed,
    );
    unawaited(
      _snap(
        direction,
        from: turn.progress,
        to: flips ? 1 : 0,
        velocity: CubeGestureRules.snapVelocity(speed, cubeSize: _cubeSize),
      ),
    );
  }

  /// The drag was taken over by another gesture or the system: the cube
  /// returns to rest without flipping.
  void dragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _axis = null;
    _setTurn(CubeGestureRules.rest);
  }

  /// Snaps the cube a quarter-turn in [direction] and lands on the new face,
  /// as a released swipe would. Ignored while the cube is snapping.
  void flip(FlipDirection direction) {
    if (!acceptsInput || _dragging) return;
    unawaited(_snap(direction, from: 0, to: 1));
  }

  /// Springs the turn toward [direction] from [from] to [to] (0 rest, 1 the
  /// next face) starting at [velocity] quarter-turns per second; on reaching
  /// the next face, lands and squashes.
  Future<void> _snap(
    FlipDirection direction, {
    required double from,
    required double to,
    double velocity = 0,
  }) async {
    _phase = _Phase.snapping;
    _snapDirection = direction;
    try {
      _controller.value = from;
      await _controller
          .animateWith(_motion.snap(from: from, to: to, velocity: velocity))
          .orCancel;
      if (to == 0) return;
      _land(direction);
      _phase = _Phase.squashing;
      _controller.value = 0;
      await _controller.animateTo(1, duration: _motion.squashDuration).orCancel;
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

  void _onTick() {
    switch (_phase) {
      case _Phase.snapping:
        _setTurn((direction: _snapDirection, progress: _controller.value));
      case _Phase.squashing:
        notifyListeners();
      case _Phase.idle:
        break;
    }
  }

  /// Commits the flip in [direction]: the new face is active and upright.
  void _land(FlipDirection direction) {
    _orientation = _orientation.flip(direction);
    _landedAxis = direction.axis;
    _turn = CubeGestureRules.rest;
    notifyListeners();
    _landed.add(activeFace);
    unawaited(_haptics.lightTick());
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
    unawaited(_landed.close());
    super.dispose();
  }

  Future<void> _loadFaces() async {
    final faces = await _facesRepository.loadFaces();
    if (_disposed) return;
    _faces = _bySlot(faces);
    notifyListeners();
  }
}

enum _Phase { idle, snapping, squashing }

/// Ticks the view model's animation from the scheduler. The view model has
/// no widget, so its ticker is not muted by `TickerMode`.
final class _Vsync implements TickerProvider {
  const new();

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

Map<FaceSlot, Face> _bySlot(List<Face> faces) => {
  for (final face in faces) face.slot: face,
};
