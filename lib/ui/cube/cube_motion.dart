import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';

/// How the cube moves after a release: the spring snap to a face (or back to
/// rest), the squash-and-stretch when it lands, and the hop when a session
/// finishes.
///
/// Every snap, squash and hop parameter lives here, so a different profile
/// (such as one for Reduce Motion) can be swapped in by giving the view
/// model another [CubeMotion]. `AppTheme.cubeMotion` names the standard
/// profile; this class is kept apart from `AppTheme` so the view model can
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
    required this.finishDuration,
    required this.hop,
    this.easedSnap,
  });

  /// How long a finish takes, with or without reduced motion.
  static const Duration finish = Duration(milliseconds: 600);

  /// How long every snap takes when Reduce Motion is on.
  static const Duration reducedSnap = Duration(milliseconds: 250);

  /// How every snap eases when Reduce Motion is on: gently in and out, with
  /// no overshoot.
  static const Curve reducedCurve = Curves.easeInOut;

  /// The PRD's snap: a spring (stiffness 300, damping ratio 0.6) that
  /// overshoots slightly and settles in about 450 ms, then a 160 ms squash
  /// of 1.04 / 0.96; a finish hops the cube 6% of its edge over 600 ms.
  static const standard = CubeMotion(
    stiffness: 300,
    dampingRatio: 0.6,
    settleDistance: 0.01,
    settleSpeed: 0.2,
    maxSnapSpeed: 6,
    snapDuration: Duration(milliseconds: 450),
    squashDuration: Duration(milliseconds: 160),
    squash: 0.04,
    finishDuration: finish,
    hop: 0.06,
  );

  /// For Reduce Motion: every snap is a simple 250 ms ease in and out with
  /// no overshoot, the landed cube neither squashes nor stretches, and a
  /// finish does not hop it. The finish still takes as long, so the ring
  /// refills before any auto-roll.
  static const reduced = CubeMotion(
    stiffness: 300,
    dampingRatio: 1,
    settleDistance: 0.01,
    settleSpeed: 0.2,
    maxSnapSpeed: 6,
    snapDuration: reducedSnap,
    squashDuration: Duration.zero,
    squash: 0,
    finishDuration: finish,
    hop: 0,
    easedSnap: reducedCurve,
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

  /// How long a finish takes: the ring bursts and refills while the cube
  /// hops, before any auto-roll.
  final Duration finishDuration;

  /// How high the cube hops at the top of a finish, as a fraction of its
  /// edge: 0 for no hop.
  final double hop;

  /// If given, every snap follows this curve over [snapDuration] instead of
  /// the spring, ignoring the release speed: no overshoot.
  final Curve? easedSnap;

  /// The snap from [from] to [to] (fractions of a quarter-turn), starting at
  /// [velocity] quarter-turns per second.
  Simulation snap({
    required double from,
    required double to,
    double velocity = 0,
  }) => switch (easedSnap) {
    final curve? => _EasedSimulation(
      from: from,
      to: to,
      curve: curve,
      seconds: snapDuration.inMicroseconds / Duration.microsecondsPerSecond,
    ),
    null => _spring(from: from, to: to, velocity: velocity),
  };

  Simulation _spring({
    required double from,
    required double to,
    required double velocity,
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

/// From [from] to [to] along [curve] in [seconds], then still.
final class _EasedSimulation extends Simulation {
  new({
    required this.from,
    required this.to,
    required this.curve,
    required this.seconds,
  });

  final double from;
  final double to;
  final Curve curve;
  final double seconds;

  double _t(double time) => (time / seconds).clamp(0.0, 1.0);

  @override
  double x(double time) => from + (to - from) * curve.transform(_t(time));

  @override
  double dx(double time) {
    const h = 1e-4;
    return (x(time + h) - x(time - h)) / (2 * h);
  }

  @override
  bool isDone(double time) => time >= seconds;
}
