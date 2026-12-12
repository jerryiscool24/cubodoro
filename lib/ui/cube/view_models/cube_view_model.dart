import 'dart:async';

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
/// For now a swipe flips the cube instantly on release; drag-follow and the
/// spring snap build on the same drag commands.
class CubeViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading the faces.
  new({required this._facesRepository}) {
    unawaited(_loadFaces());
  }

  final FacesRepository _facesRepository;
  final _landed = StreamController<FaceSlot>.broadcast();

  CubeOrientation _orientation = CubeOrientation.initial;
  Map<FaceSlot, Face> _faces = _bySlot(Face.defaults);
  double _dragX = 0;
  double _dragY = 0;
  bool _disposed = false;

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _orientation;

  /// The face toward the viewer: the selected face.
  FaceSlot get activeFace => _orientation.activeFace;

  /// The duration face in [slot], or null for the Clock face.
  Face? faceIn(FaceSlot slot) => _faces[slot];

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _landed.stream;

  /// A finger touched down on the cube.
  void dragStart() {
    _dragX = 0;
    _dragY = 0;
  }

  /// The finger moved by ([dx], [dy]) logical px (y grows downward).
  void dragUpdate(double dx, double dy) {
    _dragX += dx;
    _dragY += dy;
  }

  /// The finger lifted: flips along the drag's dominant axis if it moved at
  /// least the direction-lock distance.
  void dragEnd() {
    final direction = _swipeDirection(_dragX, _dragY);
    if (direction != null) flip(direction);
  }

  /// Flips the cube a quarter-turn in [direction] and lands on the new face.
  void flip(FlipDirection direction) {
    _orientation = _orientation.flip(direction);
    notifyListeners();
    _landed.add(activeFace);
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

FlipDirection? _swipeDirection(double dx, double dy) {
  final horizontal = dx.abs() >= dy.abs();
  final distance = horizontal ? dx.abs() : dy.abs();
  if (distance < CubeGestureRules.directionLockDistance) return null;
  if (horizontal) return dx > 0 ? FlipDirection.right : FlipDirection.left;
  return dy > 0 ? FlipDirection.down : FlipDirection.up;
}

Map<FaceSlot, Face> _bySlot(List<Face> faces) => {
  for (final face in faces) face.slot: face,
};
