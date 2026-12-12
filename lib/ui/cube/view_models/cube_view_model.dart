import 'dart:async';
import 'dart:math' as math;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:flutter/foundation.dart';

/// The hub of the cube screen: the only thing the cube widgets talk to.
///
/// Owns the committed [orientation] and the drag in progress, and combines
/// the faces from [FacesRepository] with the cube maths. The active face is
/// always derived from [orientation], never stored.
///
/// While a finger drags, the cube turns with it ([dragDirection],
/// [dragProgress]). On release it flips or returns to rest instantly; the
/// spring snap animates the same release.
class CubeViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading the faces.
  new({required this._facesRepository}) {
    unawaited(_loadFaces());
  }

  final FacesRepository _facesRepository;
  final _landed = StreamController<FaceSlot>.broadcast();

  CubeOrientation _orientation = CubeOrientation.initial;
  Map<FaceSlot, Face> _faces = _bySlot(Face.defaults);
  double _cubeSize = 1;
  double _dragX = 0;
  double _dragY = 0;
  _Axis? _axis;
  _Turn _turn = _rest;
  bool _disposed = false;

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _orientation;

  /// The face toward the viewer: the selected face.
  FaceSlot get activeFace => _orientation.activeFace;

  /// The duration face in [slot], or null for the Clock face.
  Face? faceIn(FaceSlot slot) => _faces[slot];

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _landed.stream;

  /// The way the drag in progress is turning the cube, or null before the
  /// finger has moved far enough to lock to an axis.
  FlipDirection? get dragDirection => _turn.direction;

  /// How far the drag in progress has turned the cube toward
  /// [dragDirection], as a fraction of a quarter-turn: 0 at rest, capped at 1.
  double get dragProgress => _turn.progress;

  /// A finger touched down on a cube of edge [cubeSize] logical px.
  void dragStart({required double cubeSize}) {
    _cubeSize = cubeSize;
    _dragX = 0;
    _dragY = 0;
    _axis = null;
    _setTurn(_rest);
  }

  /// The finger moved by ([dx], [dy]) logical px (y grows downward).
  ///
  /// Once the finger has moved [CubeGestureRules.directionLockDistance] from
  /// where it touched down, the drag locks to the dominant axis and the cube
  /// turns with the finger along it; movement across that axis is ignored.
  void dragUpdate(double dx, double dy) {
    _dragX += dx;
    _dragY += dy;
    _axis ??= _lockAxis(_dragX, _dragY);
    _setTurn(_turnFor(_axis, _dragX, _dragY, _cubeSize));
  }

  /// The finger lifted, moving at ([velocityX], [velocityY]) logical px per
  /// second: flips if the drag passed [CubeGestureRules.flipProgress] or was
  /// flung toward its direction, otherwise returns to rest.
  void dragEnd([double velocityX = 0, double velocityY = 0]) {
    final turn = _turn;
    final axis = _axis;
    dragCancel();
    final direction = turn.direction;
    if (axis == null || direction == null) return;
    final velocity = axis == _Axis.horizontal ? velocityX : -velocityY;
    if (CubeGestureRules.shouldFlip(
      progress: turn.progress,
      velocity: _towards(direction, velocity),
    )) {
      flip(direction);
    }
  }

  /// The drag was taken over by another gesture or the system: the cube
  /// returns to rest without flipping.
  void dragCancel() {
    _axis = null;
    _setTurn(_rest);
  }

  /// Flips the cube a quarter-turn in [direction] and lands on the new face.
  void flip(FlipDirection direction) {
    _orientation = _orientation.flip(direction);
    notifyListeners();
    _landed.add(activeFace);
  }

  void _setTurn(_Turn turn) {
    if (turn == _turn) return;
    _turn = turn;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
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

enum _Axis { horizontal, vertical }

/// A drag's turn of the cube: which way, and how far as a fraction of a
/// quarter-turn.
typedef _Turn = ({FlipDirection? direction, double progress});

const _Turn _rest = (direction: null, progress: 0);

_Axis? _lockAxis(double dx, double dy) {
  final moved = math.sqrt(dx * dx + dy * dy);
  if (moved < CubeGestureRules.directionLockDistance) return null;
  return dx.abs() >= dy.abs() ? _Axis.horizontal : _Axis.vertical;
}

_Turn _turnFor(_Axis? axis, double dx, double dy, double cubeSize) {
  if (axis == null) return _rest;
  // Signed so that positive means right (horizontal) or up (vertical).
  final along = axis == _Axis.horizontal ? dx : -dy;
  if (along == 0) return _rest;
  final direction = switch (axis) {
    _Axis.horizontal => along > 0 ? FlipDirection.right : FlipDirection.left,
    _Axis.vertical => along > 0 ? FlipDirection.up : FlipDirection.down,
  };
  final progress = along.abs() / CubeGestureRules.quarterTurnDistance(cubeSize);
  return (direction: direction, progress: math.min(progress, 1));
}

/// [velocity] (positive right or up) as speed toward [direction]; negative
/// when the finger is moving back.
double _towards(FlipDirection direction, double velocity) =>
    switch (direction) {
      FlipDirection.right || FlipDirection.up => velocity,
      FlipDirection.left || FlipDirection.down => -velocity,
    };

Map<FaceSlot, Face> _bySlot(List<Face> faces) => {
  for (final face in faces) face.slot: face,
};
