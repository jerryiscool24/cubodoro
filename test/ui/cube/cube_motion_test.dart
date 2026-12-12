import 'dart:math' as math;

import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected values come from the PRD's "Interaction and animation spec":
// a spring (stiffness ~300, damping ratio ~0.6, ~450 ms) that overshoots
// slightly, then a 160 ms squash of 1.04 / 0.96.
void main() {
  group('CubeMotion.standard', () {
    const motion = CubeMotion.standard;

    /// Seconds until [motion]'s snap from [from] to [to] settles, and the
    /// furthest it goes past [to].
    (double, double) run(double from, double to) {
      final snap = motion.snap(from: from, to: to);
      var t = 0.0;
      var overshoot = 0.0;
      while (!snap.isDone(t)) {
        overshoot = math.max(overshoot, (snap.x(t) - to) * (to - from).sign);
        t += 1 / 1000;
      }
      return (t, overshoot);
    }

    test('a full flip settles in about 450 ms', () {
      final (seconds, _) = run(0, 1);

      expect(motion.snapDuration, const Duration(milliseconds: 450));
      expect(seconds, closeTo(0.45, 0.05));
    });

    test('overshoots the face slightly', () {
      final (_, overshoot) = run(0.3, 1);

      expect(overshoot, inExclusiveRange(0.02, 0.15));
    });

    test('springs back with the same spring', () {
      final (_, overshoot) = run(0.25, 0);

      expect(overshoot, greaterThan(0));
    });

    test('squashes 1.04 / 0.96 for 160 ms', () {
      expect(motion.squashDuration, const Duration(milliseconds: 160));
      expect(motion.squash, 0.04);
    });
  });

  // The PRD's Reduce Motion row: simple eased 250 ms flips, with no
  // overshoot, squash, hop or pulse.
  group('CubeMotion.reduced', () {
    const motion = CubeMotion.reduced;

    /// The furthest [snap] goes from 0 over 250 ms, sampled each ms.
    double furthest(Simulation snap) {
      var furthest = 0.0;
      for (var ms = 0; ms <= 250; ms++) {
        furthest = math.max(furthest, snap.x(ms / 1000));
      }
      return furthest;
    }

    test('a full flip is an eased 250 ms turn that never overshoots', () {
      final snap = motion.snap(from: 0, to: 1);

      expect(snap.isDone(0.24), isFalse);
      expect(snap.isDone(0.25), isTrue);
      expect(snap.x(0.25), 1);
      expect(furthest(snap), 1);
      // Eased: slow to start, half-way at half-time.
      expect(snap.x(0.025), lessThan(0.05));
      expect(snap.x(0.125), closeTo(0.5, 0.01));
    });

    test('a fling does not push the turn past its face', () {
      final snap = motion.snap(from: 0.4, to: 1, velocity: 6);

      expect(furthest(snap), 1);
    });

    test('springs back without passing rest', () {
      final snap = motion.snap(from: 0.25, to: 0);
      var nearest = 1.0;
      for (var ms = 0; ms <= 250; ms++) {
        nearest = math.min(nearest, snap.x(ms / 1000));
      }

      expect(nearest, 0);
      expect(snap.isDone(0.25), isTrue);
    });

    test('neither squashes nor hops', () {
      expect(motion.squash, 0);
      expect(motion.squashDuration, Duration.zero);
      expect(motion.hop, 0);
    });
  });
}
