import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:cubodoro/domain/cube/flip_direction.dart';

/// A drag's turn of the cube: which way, and how far as a fraction of a
/// quarter-turn.
typedef CubeTurn = ({FlipDirection? direction, double progress});

/// The cube's swipe gestures (PRD "Gesture rules"): the named thresholds and
/// the pure rules that turn finger travel into a turn of the cube.
///
/// `AppTheme` names the thresholds; they live here so the view model can
/// read them without importing Material.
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

  /// The cube at rest: no direction, no turn.
  static const CubeTurn rest = (direction: null, progress: 0);

  /// The axis a drag that has moved [travel] locks to, or null until it has
  /// moved [directionLockDistance].
  static FlipAxis? lockAxis(Offset travel) {
    if (travel.distance < directionLockDistance) return null;
    return travel.dx.abs() >= travel.dy.abs()
        ? FlipAxis.horizontal
        : FlipAxis.vertical;
  }

  /// [value] (y growing downward, as on screen) measured along [axis],
  /// positive right or up.
  static double alongAxis(FlipAxis axis, Offset value) => switch (axis) {
    FlipAxis.horizontal => value.dx,
    FlipAxis.vertical => -value.dy,
  };

  /// The turn of a cube of edge [cubeSize] after the finger travelled
  /// [travel] along the locked [axis]; at rest while no axis is locked.
  ///
  /// Turned by an angle a, the front face's centre sits half an edge times
  /// sin(a) from where it rested, so the cube turns by asin(travel / half an
  /// edge) to keep that face under the finger: rotation tracks it 1:1. Once
  /// the finger passes half an edge the turn stays at a quarter-turn.
  static CubeTurn turnFor(
    FlipAxis? axis,
    Offset travel, {
    required double cubeSize,
  }) {
    if (axis == null) return rest;
    final along = alongAxis(axis, travel);
    if (along == 0) return rest;
    final reach = math.min(along.abs() / (cubeSize / 2), 1);
    return (
      direction: FlipDirection.along(axis, along),
      progress: math.asin(reach) / maxTurn,
    );
  }

  /// A finger [speed] in px/s as the speed, in quarter-turns per second, at
  /// which it turns a cube of edge [cubeSize] near rest.
  static double snapVelocity(double speed, {required double cubeSize}) =>
      speed / (cubeSize / 2) / maxTurn;

  /// Whether releasing a drag that turned the cube [progress] of a
  /// quarter-turn, with the finger moving at [velocity] px/s toward the
  /// drag's direction (negative when moving back), flips the cube.
  static bool shouldFlip({required double progress, required double velocity}) {
    if (velocity.abs() >= flingVelocity) return velocity > 0;
    return progress >= flipProgress;
  }
}
