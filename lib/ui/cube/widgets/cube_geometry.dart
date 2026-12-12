import 'dart:math' as math;

import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/cube/int_vector3.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:flutter/widgets.dart';

/// Where each face of a cube of edge [size] sits on screen, as `Matrix4`s.
///
/// Built from the committed [orientation] plus an optional [turn]: an extra
/// rotation in viewer coordinates (x right, y up, z toward the viewer) laid
/// over it, such as a drag in progress. At rest [turn] is the identity.
///
/// The cube is pushed back by half its edge so the front face at rest lies
/// exactly in the screen plane: it renders at its layout size, unscaled.
final class CubeGeometry {
  /// Creates the geometry for one frame.
  new({required this.orientation, required this.size, Matrix4? turn})
    : turn = turn ?? Matrix4.identity();

  /// The turn of a drag (or snap) [progress] of a quarter-turn toward
  /// [direction], as a [turn]: at 1 the cube shows the face that
  /// `orientation.flip(direction)` lands on. The front face moves with the
  /// finger.
  static Matrix4 dragTurn(FlipDirection direction, double progress) {
    final angle = progress * math.pi / 2;
    return switch (direction) {
      FlipDirection.right => Matrix4.rotationY(angle),
      FlipDirection.left => Matrix4.rotationY(-angle),
      FlipDirection.up => Matrix4.rotationX(-angle),
      FlipDirection.down => Matrix4.rotationX(angle),
    };
  }

  /// Faces turned less than this far toward the viewer count as edge-on and
  /// are not drawn.
  static const double _edgeOn = 1e-3;

  /// The committed orientation the cube last landed on.
  final CubeOrientation orientation;

  /// The cube's edge in logical px.
  final double size;

  /// Extra rotation over [orientation], in viewer coordinates.
  final Matrix4 turn;

  /// How squarely [slot] faces the viewer: 1 straight on, 0 edge-on,
  /// negative when it faces away.
  double facing(FaceSlot slot) {
    final normal = orientation.normalOf(slot);
    return turn.entry(2, 0) * normal.x +
        turn.entry(2, 1) * normal.y +
        turn.entry(2, 2) * normal.z;
  }

  /// How much to darken [slot] for its angle: 0 when it faces the viewer
  /// straight on, rising to [AppTheme.cubeEdgeShade] as it turns edge-on.
  double shadeOf(FaceSlot slot) =>
      (1 - facing(slot).clamp(0.0, 1.0)) * AppTheme.cubeEdgeShade;

  /// The faces turned toward the viewer, farthest first, so painting them in
  /// order draws nearer faces over farther ones. Back faces are skipped.
  List<FaceSlot> get visibleFaces => [
    for (final slot in FaceSlot.values)
      if (facing(slot) > _edgeOn) slot,
  ]..sort((a, b) => facing(a).compareTo(facing(b)));

  /// The transform that places [slot]'s widget, a `size`×`size` square
  /// centred on the cube, onto its side of the cube.
  Matrix4 transformOf(FaceSlot slot) {
    final normal = orientation.normalOf(slot);
    final up = orientation.upOf(slot);
    final right = up.cross(normal);
    final half = size / 2;
    return Matrix4.identity()
      ..setEntry(3, 2, AppTheme.cubePerspective)
      // Push the cube back so the resting front face sits in the screen plane.
      ..translateByDouble(0, 0, half, 1)
      // Viewer coordinates (y up, z toward the viewer) to Flutter's (y down,
      // z into the screen).
      ..multiply(_flipYZ)
      ..multiply(turn)
      ..multiply(_faceFrame(right, up, normal, half))
      // The widget's y grows downward; the face's own up is +y.
      ..multiply(_flipY);
  }
}

final _flipYZ = Matrix4.diagonal3Values(1, -1, -1);
final _flipY = Matrix4.diagonal3Values(1, -1, 1);

/// Maps face coordinates (right, up, out) onto the cube side whose outward
/// normal is [normal], [half] an edge from the centre.
Matrix4 _faceFrame(
  IntVector3 right,
  IntVector3 up,
  IntVector3 normal,
  double half,
) {
  final frame = Matrix4.identity();
  for (final (column, axis) in [right, up, normal].indexed) {
    frame
      ..setEntry(0, column, axis.x.toDouble())
      ..setEntry(1, column, axis.y.toDouble())
      ..setEntry(2, column, axis.z.toDouble());
  }
  return frame
    ..setTranslationRaw(normal.x * half, normal.y * half, normal.z * half);
}
