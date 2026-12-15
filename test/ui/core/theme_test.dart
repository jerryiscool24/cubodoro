import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Expected values come from the PRD's "Interaction and animation spec" and
// "Gesture rules", and the Phase 2 PRD's "Design language" (#48).
void main() {
  group('AppTheme follows the Phase 2 design language', () {
    final theme = AppTheme.theme;
    final scheme = theme.colorScheme;

    test('a near-black ground, with sheets and hairlines', () {
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF0E0F12));
      expect(scheme.surface, const Color(0xFF17191D));
      expect(theme.bottomSheetTheme.backgroundColor, const Color(0xFF17191D));
      expect(scheme.outlineVariant, const Color(0xFF2A2D33));
      expect(theme.dividerColor, const Color(0xFF2A2D33));
    });

    test('the tomato accent is the primary action colour', () {
      expect(scheme.primary, const Color(0xFFFF6A3D));
      expect(AppTheme.accent, const Color(0xFFFF6A3D));
    });

    test('secondary buttons stay off the accent', () {
      final text = theme.textButtonTheme.style!.foregroundColor!.resolve({});
      expect(text, isNot(const Color(0xFFFF6A3D)));
      expect(text, scheme.onSurface);
    });

    test('cards have a 16 px radius', () {
      expect(
        theme.cardTheme.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      );
    });

    double radius(ButtonStyle style) {
      final shape = style.shape!.resolve({})! as RoundedRectangleBorder;
      return (shape.borderRadius as BorderRadius).topLeft.x;
    }

    test('filled buttons are 16 px round, the others 12', () {
      expect(radius(theme.filledButtonTheme.style!), 16);
      for (final style in [
        theme.textButtonTheme.style!,
        theme.outlinedButtonTheme.style!,
        theme.segmentedButtonTheme.style!,
      ]) {
        expect(radius(style), 12);
      }
    });

    test('filled buttons are 56 tall, outlined and text ones 48', () {
      expect(
        theme.filledButtonTheme.style!.minimumSize!.resolve({})!.height,
        56,
      );
      expect(
        theme.outlinedButtonTheme.style!.minimumSize!.resolve({})!.height,
        48,
      );
      expect(theme.textButtonTheme.style!.minimumSize!.resolve({})!.height, 48);
    });

    test('every button is at least 44 x 44', () {
      expect(AppTheme.minTapTarget, 44);
      for (final style in [
        theme.filledButtonTheme.style!,
        theme.textButtonTheme.style!,
        theme.outlinedButtonTheme.style!,
        theme.iconButtonTheme.style!,
        theme.segmentedButtonTheme.style!,
      ]) {
        final size = style.minimumSize!.resolve({})!;
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    });

    test('Space Grotesk for headings, Inter for body text', () {
      final text = theme.textTheme;
      for (final style in [
        text.displayLarge,
        text.headlineMedium,
        text.titleLarge,
        text.titleMedium,
      ]) {
        expect(style!.fontFamily, 'Space Grotesk');
      }
      for (final style in [text.bodyLarge, text.bodyMedium, text.labelLarge]) {
        expect(style!.fontFamily, 'Inter');
      }
    });
  });

  group('AppTheme palette follows the design canvas', () {
    test('text and accent tokens', () {
      expect(AppTheme.ink, const Color(0xFFF2F2F3));
      expect(AppTheme.textSoft, const Color(0xFFC9CCD2));
      expect(AppTheme.textMuted, const Color(0xFFB4B8C0));
      expect(AppTheme.textQuiet, const Color(0xFF9A9EA8));
      expect(AppTheme.textFaint, const Color(0xFF6E737D));
      expect(AppTheme.accentSoft, const Color(0xFFFF8A65));
      expect(AppTheme.onAccent, const Color(0xFF1A0A05));
      expect(AppTheme.lineStrong, const Color(0xFF3A3D44));
    });

    test('danger is one tone for text and another for fills', () {
      expect(AppTheme.danger, const Color(0xFFFF6B6B));
      expect(AppTheme.dangerFill, const Color(0xFFE5484D));
    });

    test('reading text keeps 4.5:1 on the ground and on sheets', () {
      for (final text in [
        AppTheme.ink,
        AppTheme.textSoft,
        AppTheme.textMuted,
        AppTheme.textQuiet,
      ]) {
        for (final surface in [AppTheme.ground, AppTheme.sheet]) {
          expect(_contrast(text, surface), greaterThanOrEqualTo(4.5));
        }
      }
    });

    test('text on tomato and on danger fills keeps 4.5:1', () {
      expect(_contrast(AppTheme.onAccent, AppTheme.accent), greaterThan(4.5));
      expect(
        _contrast(AppTheme.onAccent, AppTheme.dangerFill),
        greaterThan(4.5),
      );
    });

    test('the Material scheme follows the tokens', () {
      final scheme = AppTheme.theme.colorScheme;
      expect(scheme.onPrimary, AppTheme.onAccent);
      expect(scheme.onSurfaceVariant, AppTheme.textQuiet);
      expect(scheme.error, AppTheme.danger);
    });
  });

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

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final hi = _luminance(a) > _luminance(b) ? a : b;
  final lo = identical(hi, a) ? b : a;
  return (_luminance(hi) + 0.05) / (_luminance(lo) + 0.05);
}
