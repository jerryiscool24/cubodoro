import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = 200.0;
const _red = Color(0xFFEF5350);

/// On a 200 px face the corners round off 16 px (8%): the Clock face's
/// label must stay at least that far in from every edge.
const _clockClearance = 16.0;

void main() {
  Future<void> pumpFace(
    WidgetTester tester,
    FaceWidget face, {
    ThemeData? theme,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Center(
        child: SizedBox.square(dimension: _size, child: face),
      ),
    ),
  );

  FaceWidget durationFace(String label, Duration time) =>
      FaceWidget(label: label, size: _size, ringColor: _red, time: time);

  T painterOf<T extends CustomPainter>(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.byWidgetPredicate(
                  (widget) => widget is CustomPaint && widget.painter is T,
                ),
              )
              .painter!
          as T;

  group('the Clock face', () {
    const clock = FaceWidget(label: 'Clock', size: _size);

    testWidgets('centres its label', (tester) async {
      await pumpFace(tester, clock);

      final face = tester.getRect(find.byType(FaceWidget));
      final text = tester.getRect(find.text('Clock'));
      expect(text.center.dx, closeTo(face.center.dx, 0.5));
      expect(text.center.dy, closeTo(face.center.dy, 0.5));
    });

    testWidgets('draws no digits and no ring', (tester) async {
      await pumpFace(tester, clock);

      bool paints<T>(Widget widget) =>
          widget is CustomPaint && widget.painter is T;
      expect(find.byWidgetPredicate(paints<SevenSegmentPainter>), findsNothing);
      expect(find.byWidgetPredicate(paints<SegmentRingPainter>), findsNothing);
    });

    testWidgets('shrinks a long label to stay inside the corners', (
      tester,
    ) async {
      const label = 'An unreasonably long label for one face';
      await pumpFace(tester, const FaceWidget(label: label, size: _size));

      final inside = tester
          .getRect(find.byType(FaceWidget))
          .deflate(_clockClearance);
      final text = tester.getRect(find.text(label));
      expect(inside.contains(text.topLeft), isTrue);
      expect(inside.contains(text.bottomRight), isTrue);
      expect(tester.takeException(), isNull);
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
      expect(ring.color, _red);
      expect(ring.trackColor.r, _red.r);
      expect(ring.trackColor.g, _red.g);
      expect(ring.trackColor.b, _red.b);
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

    testWidgets('keeps its label inside the ring, below the digits', (
      tester,
    ) async {
      const label = 'An unreasonably long label for one face';
      await pumpFace(tester, durationFace(label, const Duration(minutes: 25)));

      final ring = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is SegmentRingPainter,
        ),
      );
      final digits = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is SevenSegmentPainter,
        ),
      );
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
