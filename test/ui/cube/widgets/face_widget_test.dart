import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import 'face_widget_harness.dart';

/// On a 200 px face the corners round off 16 px (8%): the Clock face's
/// label must stay at least that far in from every edge.
const _clockClearance = 16.0;

void main() {
  group('the Clock face', () {
    const clock = FaceWidget(label: 'Clock', size: faceSize);

    testWidgets('centres its label', (tester) async {
      await pumpFace(tester, clock);

      final face = tester.getRect(find.byType(FaceWidget));
      final text = tester.getRect(find.text('Clock'));
      expect(text.center.dx, closeTo(face.center.dx, 0.5));
      expect(text.center.dy, closeTo(face.center.dy, 0.5));
    });

    testWidgets('draws no digits and no ring', (tester) async {
      await pumpFace(tester, clock);

      expect(findPainter<SevenSegmentPainter>(), findsNothing);
      expect(findPainter<SegmentRingPainter>(), findsNothing);
    });

    testWidgets('shrinks a long label to stay inside the corners', (
      tester,
    ) async {
      const label = 'An unreasonably long label for one face';
      await pumpFace(tester, const FaceWidget(label: label, size: faceSize));

      final inside = tester
          .getRect(find.byType(FaceWidget))
          .deflate(_clockClearance);
      final text = tester.getRect(find.text(label));
      expect(inside.contains(text.topLeft), isTrue);
      expect(inside.contains(text.bottomRight), isTrue);
      expect(tester.takeException(), isNull);
    });

    group("with today's rounds", () {
      const withRounds = FaceWidget(
        label: 'Clock',
        size: faceSize,
        dailyRounds: (
          rounds: 3,
          goal: 8,
          semanticsLabel: '3 of 8 focus rounds today',
        ),
      );

      testWidgets("draws a dot per goal slot in the theme's text colour", (
        tester,
      ) async {
        await pumpFace(tester, withRounds, theme: AppTheme.dark);

        final dots = painterOf<DailyDotsPainter>(tester);
        expect((dots.rounds, dots.goal), (3, 8));
        expect(dots.color, AppTheme.dark.colorScheme.onSurface);
      });

      testWidgets('puts the dots below the label, inside the corners', (
        tester,
      ) async {
        await pumpFace(tester, withRounds);

        final inside = tester
            .getRect(find.byType(FaceWidget))
            .deflate(_clockClearance);
        final label = tester.getRect(find.text('Clock'));
        final dots = tester.getRect(findPainter<DailyDotsPainter>());
        expect(dots.top, greaterThanOrEqualTo(label.bottom));
        expect(inside.contains(label.topLeft), isTrue);
        expect(inside.contains(dots.bottomRight), isTrue);
      });

      testWidgets('reads the rounds out to a screen reader', (tester) async {
        await pumpFace(tester, withRounds);

        expect(find.bySemanticsLabel('3 of 8 focus rounds today'), findsOne);
      });
    });
  });

  group('an idle duration face', () {
    for (final (minutes, digits) in const [
      (25, '25:00'),
      (5, '05:00'),
      (120, '120:00'),
    ]) {
      testWidgets('shows $minutes minutes as $digits', (tester) async {
        await pumpFace(
          tester,
          durationFace('$minutes', Duration(minutes: minutes)),
        );

        expect(painterOf<SevenSegmentPainter>(tester).text, digits);
      });
    }

    testWidgets('shows seconds too', (tester) async {
      await pumpFace(
        tester,
        durationFace('25', const Duration(minutes: 24, seconds: 7)),
      );

      expect(painterOf<SevenSegmentPainter>(tester).text, '24:07');
    });

    testWidgets('frames the digits in an unlit ring of its colour', (
      tester,
    ) async {
      await pumpFace(tester, durationFace('25', const Duration(minutes: 25)));

      final ring = painterOf<SegmentRingPainter>(tester);
      expect(ring.lit, 0);
      expect(ring.color, faceRed);
      expect(ring.trackColor.r, faceRed.r);
      expect(ring.trackColor.g, faceRed.g);
      expect(ring.trackColor.b, faceRed.b);
      expect(ring.trackColor.a, lessThan(1));
    });

    testWidgets("draws its digits in the theme's text colour, light and "
        'dark', (tester) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await pumpFace(
          tester,
          durationFace('25', const Duration(minutes: 25)),
          theme: theme,
        );
        await tester.pumpAndSettle(); // MaterialApp animates theme changes.

        expect(
          painterOf<SevenSegmentPainter>(tester).color,
          theme.colorScheme.onSurface,
        );
      }
    });

    testWidgets('shows its kind under its label, inside the ring', (
      tester,
    ) async {
      await pumpFace(
        tester,
        const FaceWidget(
          label: '25',
          size: faceSize,
          ringColor: faceRed,
          time: Duration(minutes: 25),
          kind: 'focus',
        ),
      );

      final ring = tester.getRect(findPainter<SegmentRingPainter>());
      final label = tester.getRect(find.text('25'));
      final kind = tester.getRect(find.text('focus'));
      expect(kind.top, greaterThanOrEqualTo(label.bottom));
      expect(kind.center.dx, closeTo(ring.center.dx, 0.5));
      final innerRadius =
          ring.shortestSide / 2 -
          ring.shortestSide * SegmentRingPainter.thicknessFraction;
      for (final corner in [kind.bottomLeft, kind.bottomRight]) {
        expect((corner - ring.center).distance, lessThan(innerRadius));
      }
    });

    testWidgets('keeps its label inside the ring, below the digits', (
      tester,
    ) async {
      const label = 'An unreasonably long label for one face';
      await pumpFace(tester, durationFace(label, const Duration(minutes: 25)));

      final ring = tester.getRect(findPainter<SegmentRingPainter>());
      final digits = tester.getRect(findPainter<SevenSegmentPainter>());
      final text = tester.getRect(find.text(label));
      final ringThickness =
          ring.shortestSide * SegmentRingPainter.thicknessFraction;
      // Every corner of the label lies inside the ring's inner circle.
      final innerRadius = ring.shortestSide / 2 - ringThickness;
      for (final corner in [
        text.topLeft,
        text.topRight,
        text.bottomLeft,
        text.bottomRight,
      ]) {
        expect((corner - ring.center).distance, lessThan(innerRadius));
      }
      expect(text.top, greaterThanOrEqualTo(digits.bottom));
      expect(text.center.dx, closeTo(ring.center.dx, 0.5));
      expect(tester.takeException(), isNull);
    });
  });
}
