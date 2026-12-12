import 'package:cubodoro/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected values come from the PRD's "Interaction and animation spec".
void main() {
  group('AppTheme timings match the PRD', () {
    test('cube motion', () {
      expect(AppTheme.snapDuration, const Duration(milliseconds: 450));
      expect(AppTheme.landDuration, const Duration(milliseconds: 160));
      expect(AppTheme.editFaceFlipDuration, const Duration(milliseconds: 350));
      expect(AppTheme.finishDuration, const Duration(milliseconds: 600));
      expect(
        AppTheme.reducedMotionFlipDuration,
        const Duration(milliseconds: 250),
      );
    });

    test('timer feedback', () {
      expect(AppTheme.armDelay, const Duration(milliseconds: 1500));
      expect(AppTheme.countdownPulse, const Duration(milliseconds: 1200));
      expect(AppTheme.lastMinutePulse, const Duration(seconds: 1));
    });

    test('gestures', () {
      expect(AppTheme.longPressDuration, const Duration(milliseconds: 500));
    });
  });
}
