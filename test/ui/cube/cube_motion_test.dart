import 'dart:math' as math;

import 'package:cubodoro/ui/cube/cube_motion.dart';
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
}
