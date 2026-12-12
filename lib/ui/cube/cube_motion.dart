import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';

/// How the cube moves after a release: the spring snap to a face (or back to
/// rest) and the squash-and-stretch when it lands.
///
/// Every snap and squash parameter lives here, so a different profile (such
/// as one for Reduce Motion) can be swapped in by giving the view model
/// another [CubeMotion]. `AppTheme.cubeMotion` names the standard profile;
/// this class is kept apart from `AppTheme` so the view model can
/// read it without importing Material.
@immutable
final class CubeMotion {
  /// Creates a motion profile.
  const new({
    required this.stiffness,
    required this.dampingRatio,
    required this.settleDistance,
    required this.settleSpeed,
    required this.maxSnapSpeed,
    required this.snapDuration,
    required this.squashDuration,
    required this.squash,
  });

  /// The PRD's snap: a spring (stiffness 300, damping ratio 0.6) that
  /// overshoots slightly and settles in about 450 ms, then a 160 ms squash
  /// of 1.04 / 0.96.
  static const standard = CubeMotion(
    stiffness: 300,
    dampingRatio: 0.6,
    settleDistance: 0.01,
    settleSpeed: 0.2,
    maxSnapSpeed: 6,
    snapDuration: Duration(milliseconds: 450),
    squashDuration: Duration(milliseconds: 160),
    squash: 0.04,
  );

  /// The snap spring's stiffness, for a mass of 1.
  final double stiffness;

  /// The snap spring's damping ratio: below 1 it overshoots before settling.
  final double dampingRatio;

  /// How close to its target, as a fraction of a quarter-turn, the snap must
  /// be to count as settled.
  final double settleDistance;

  /// How slow, in quarter-turns per second, the snap must be to count as
  /// settled.
  final double settleSpeed;

  /// The fastest a fling can start the snap, in quarter-turns per second, so
  /// a hard fling does not swing the cube far past the face.
  final double maxSnapSpeed;

  /// About how long a full snap takes to settle. The spring's [stiffness]
  /// and [dampingRatio] are tuned so it does; the spring, not this value,
  /// times the snap.
  final Duration snapDuration;

  /// How long the landed cube squashes and stretches back.
  final Duration squashDuration;

  /// How much the landed cube squashes along the flip and stretches across
  /// it at the peak: 0.04 means scales of 0.96 and 1.04.
  final double squash;

  /// The snap from [from] to [to] (fractions of a quarter-turn), starting at
  /// [velocity] quarter-turns per second.
  Simulation snap({
    required double from,
    required double to,
    double velocity = 0,
  }) => SpringSimulation(
    SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: stiffness,
      ratio: dampingRatio,
    ),
    from,
    to,
    velocity.clamp(-maxSnapSpeed, maxSnapSpeed),
    tolerance: Tolerance(distance: settleDistance, velocity: settleSpeed),
  );
}
