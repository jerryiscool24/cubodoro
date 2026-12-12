import 'package:meta/meta.dart';

/// An exact 3D vector of integers, used for the cube's axes.
///
/// The cube only ever rests on quarter-turns, so every axis it needs is a
/// signed unit vector along x, y or z and integer maths keeps it drift-free.
///
/// Coordinates are those of the viewer: x points right, y points up and z
/// points out of the screen toward the viewer.
@immutable
final class IntVector3 {
  /// Creates the vector (x, y, z).
  const new(this.x, this.y, this.z);

  /// Points to the right of the screen.
  static const right = IntVector3(1, 0, 0);

  /// Points to the top of the screen.
  static const up = IntVector3(0, 1, 0);

  /// Points out of the screen, toward the viewer.
  static const towardViewer = IntVector3(0, 0, 1);

  /// Points to the left of the screen.
  static const left = IntVector3(-1, 0, 0);

  /// Points to the bottom of the screen.
  static const down = IntVector3(0, -1, 0);

  /// Points into the screen, away from the viewer.
  static const awayFromViewer = IntVector3(0, 0, -1);

  /// The x component (rightward).
  final int x;

  /// The y component (upward).
  final int y;

  /// The z component (toward the viewer).
  final int z;

  /// This vector pointing the opposite way.
  IntVector3 operator -() => IntVector3(-x, -y, -z);

  /// The cross product `this × other`.
  IntVector3 cross(IntVector3 other) => IntVector3(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );

  @override
  bool operator ==(Object other) =>
      other is IntVector3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'IntVector3($x, $y, $z)';
}
