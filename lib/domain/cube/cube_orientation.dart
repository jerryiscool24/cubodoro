import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/cube/int_vector3.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:meta/meta.dart';

/// Which way the cube is turned, as an exact integer 3×3 rotation matrix.
///
/// The matrix maps the cube's own axes to the viewer's (x right, y up, z
/// toward the viewer). It is only ever multiplied by quarter-turns, so it stays
/// integer and never drifts.
///
/// The active face is derived from the matrix, never stored.
@immutable
final class CubeOrientation {
  const new _(this._matrix);

  /// The orientation of a fresh install: the Clock face toward the viewer.
  static const initial = CubeOrientation._([1, 0, 0, 0, 1, 0, 0, 0, 1]);

  /// Row-major matrix entries.
  final List<int> _matrix;

  /// The orientation after one quarter-turn flip in [direction].
  CubeOrientation flip(FlipDirection direction) =>
      CubeOrientation._(_multiply(direction.quarterTurn, _matrix));

  /// The flips that bring [slot] toward the viewer: none if it is already
  /// there, one if it is a neighbour, two if it is on the far side.
  ///
  /// The face lands upright either way: [uprightQuarterTurns] turns its
  /// content, as for any manual flip.
  List<FlipDirection> flipsToFront(FaceSlot slot) {
    if (activeFace == slot) return const [];
    for (final first in FlipDirection.values) {
      if (flip(first).activeFace == slot) return [first];
    }
    // The far side: any two flips the same way reach it.
    return const [FlipDirection.left, FlipDirection.left];
  }

  /// The face whose outward normal points most toward the viewer.
  FaceSlot get activeFace => FaceSlot.values.reduce(
    (best, slot) => normalOf(slot).z > normalOf(best).z ? slot : best,
  );

  /// Where [slot]'s outward normal points, in viewer coordinates.
  IntVector3 normalOf(FaceSlot slot) => _apply(_cubeNormal(slot));

  /// Where the "up" of [slot]'s own content points, in viewer coordinates,
  /// before any upright correction.
  IntVector3 upOf(FaceSlot slot) => _apply(_cubeUp(slot));

  /// How many clockwise quarter-turns to give [slot]'s content so it reads
  /// upright when that face is toward the viewer.
  ///
  /// For the active face this is its upright turn now. For a face one flip
  /// away it is the turn it will need once that flip lands, so its content is
  /// already upright as it rolls into view and never jumps on landing. The
  /// face on the far side gets the turn it would need after two flips up.
  int uprightQuarterTurns(FaceSlot slot) {
    final normal = normalOf(slot);
    final up = switch (normal) {
      IntVector3(z: 1) => upOf(slot),
      IntVector3(y: -1) => _turn(FlipDirection.up, upOf(slot)),
      IntVector3(y: 1) => _turn(FlipDirection.down, upOf(slot)),
      IntVector3(x: 1) => _turn(FlipDirection.left, upOf(slot)),
      IntVector3(x: -1) => _turn(FlipDirection.right, upOf(slot)),
      _ => _turn(FlipDirection.up, _turn(FlipDirection.up, upOf(slot))),
    };
    return switch (up) {
      IntVector3(y: 1) => 0,
      IntVector3(x: -1) => 1,
      IntVector3(y: -1) => 2,
      _ => 3,
    };
  }

  @override
  bool operator ==(Object other) {
    if (other is! CubeOrientation) return false;
    for (var i = 0; i < 9; i++) {
      if (other._matrix[i] != _matrix[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_matrix);

  @override
  String toString() => 'CubeOrientation($_matrix)';

  IntVector3 _apply(IntVector3 v) => _transform(_matrix, v);
}

/// [v] after the quarter-turn a flip in [direction] applies.
IntVector3 _turn(FlipDirection direction, IntVector3 v) =>
    _transform(direction.quarterTurn, v);

/// Multiplies the row-major 3×3 matrix [m] by the vector [v].
IntVector3 _transform(List<int> m, IntVector3 v) => IntVector3(
  m[0] * v.x + m[1] * v.y + m[2] * v.z,
  m[3] * v.x + m[4] * v.y + m[5] * v.z,
  m[6] * v.x + m[7] * v.y + m[8] * v.z,
);

/// Multiplies two row-major 3×3 matrices: `a × b`.
List<int> _multiply(List<int> a, List<int> b) => List.unmodifiable([
  for (var row = 0; row < 3; row++)
    for (var col = 0; col < 3; col++)
      a[row * 3] * b[col] +
          a[row * 3 + 1] * b[3 + col] +
          a[row * 3 + 2] * b[6 + col],
]);

/// [slot]'s outward normal on the unturned cube.
IntVector3 _cubeNormal(FaceSlot slot) => switch (slot) {
  FaceSlot.clock => IntVector3.towardViewer,
  FaceSlot.first => IntVector3.right,
  FaceSlot.second => IntVector3.left,
  FaceSlot.third => IntVector3.down,
  FaceSlot.fourth => IntVector3.up,
  FaceSlot.fifth => IntVector3.awayFromViewer,
};

/// The "up" of [slot]'s own content on the unturned cube.
///
/// Side faces share the screen's up; the top face's up points away from the
/// viewer and the bottom face's toward, so each reads upright after the one
/// flip that brings it to the front of the unturned cube.
IntVector3 _cubeUp(FaceSlot slot) => switch (slot) {
  FaceSlot.third => IntVector3.towardViewer,
  FaceSlot.fourth => IntVector3.awayFromViewer,
  FaceSlot.clock ||
  FaceSlot.first ||
  FaceSlot.second ||
  FaceSlot.fifth => IntVector3.up,
};
