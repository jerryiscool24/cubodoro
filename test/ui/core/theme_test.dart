import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected values come from the PRD's "Interaction and animation spec" and
// "Gesture rules".
void main() {
  group('AppTheme timings match the PRD', () {
    test('cube motion', () {
      expect(AppTheme.snapDuration, const Duration(milliseconds: 450));
      expect(AppTheme.squashDuration, const Duration(milliseconds: 160));
      expect(AppTheme.editFaceFlipDuration, const Duration(milliseconds: 350));
      expect(
        AppTheme.cubeMotion.finishDuration,
        const Duration(milliseconds: 600),
      );
      expect(
        AppTheme.reducedMotionFlipDuration,
        const Duration(milliseconds: 250),
      );
    });

    test('the cube moves with the standard motion profile', () {
      expect(AppTheme.cubeMotion, same(CubeMotion.standard));
    });

    test('timer feedback', () {
      expect(AppTheme.armDelay, const Duration(milliseconds: 1500));
      expect(AppTheme.countdownPulse, const Duration(milliseconds: 1200));
      expect(AppTheme.lastMinutePulse, const Duration(seconds: 1));
      expect(AppTheme.lastMinute, const Duration(seconds: 60));
    });

    test('gestures', () {
      expect(AppTheme.longPressDuration, const Duration(milliseconds: 500));
      expect(AppTheme.directionLockDistance, 12);
      expect(AppTheme.flipProgress, 0.3);
      expect(AppTheme.flingVelocity, 800);
    });
  });
}
