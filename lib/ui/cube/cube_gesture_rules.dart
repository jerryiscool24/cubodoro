import 'dart:math' as math;

/// The named thresholds of the cube's swipe gestures (PRD "Gesture rules").
///
/// Kept apart from `AppTheme` so the view model can read them without
/// importing Material.
abstract final class CubeGestureRules {
  /// How far, in logical px, the finger must move before the drag locks to
  /// its dominant axis. A shorter drag is not a swipe.
  static const double directionLockDistance = 12;

  /// The fraction of a quarter-turn past which releasing a drag flips the
  /// cube; a shorter drag springs back.
  static const double flipProgress = 0.3;

  /// The speed, in logical px per second toward the drag's direction, at or
  /// above which releasing flips the cube however short the drag was.
  static const double flingVelocity = 800;

  /// The most a drag turns the cube: a quarter-turn, so one gesture never
  /// skips a face.
  static const double maxTurn = math.pi / 2;

  /// How far, in logical px, the finger travels for a quarter-turn of a cube
  /// of edge [cubeSize].
  ///
  /// The cube turns by (finger travel / half an edge) radians, so the centre
  /// of the front face moves with the finger: rotation tracks it 1:1.
  static double quarterTurnDistance(double cubeSize) => maxTurn * cubeSize / 2;

  /// Whether releasing a drag that turned the cube [progress] of a
  /// quarter-turn, with the finger moving at [velocity] px/s toward the
  /// drag's direction (negative when moving back), flips the cube.
  static bool shouldFlip({required double progress, required double velocity}) {
    if (velocity.abs() >= flingVelocity) return velocity > 0;
    return progress >= flipProgress;
  }
}
