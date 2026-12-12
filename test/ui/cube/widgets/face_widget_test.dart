import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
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

    group("with today's rounds", () {
      const withRounds = FaceWidget(
        label: 'Clock',
        size: _size,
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
        final dots = tester.getRect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.painter is DailyDotsPainter,
          ),
        );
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

  group('a timed duration face', () {
    late ValueNotifier<double> lit;

    setUp(() => lit = ValueNotifier<double>(0.25));
    tearDown(() => lit.dispose());

    FaceWidget timedFace({String? status}) => FaceWidget(
      label: '25',
      size: _size,
      ringColor: _red,
      time: const Duration(minutes: 25),
      ringLit: lit,
      status: status,
    );

    testWidgets('lights its ring as far as it is told', (tester) async {
      await pumpFace(tester, timedFace());

      expect(painterOf<SegmentRingPainter>(tester).lit, 0.25);
    });

    testWidgets('repaints the ring as it changes, without rebuilding', (
      tester,
    ) async {
      await pumpFace(tester, timedFace());
      final painter = painterOf<SegmentRingPainter>(tester);
      final ring = tester.renderObject<RenderCustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is SegmentRingPainter,
        ),
      );
      var rebuilds = 0;
      final face = tester.element(find.byType(FaceWidget));
      debugOnRebuildDirtyWidget = (element, _) {
        if (element == face) rebuilds++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);

      lit.value = 0.5;
      expect(ring.debugNeedsPaint, isTrue);
      await tester.pump();

      expect(painterOf<SegmentRingPainter>(tester), same(painter));
      expect(painter.lit, 0.5);
      expect(rebuilds, 0);
    });

    testWidgets('shows its status above the digits and keeps its label', (
      tester,
    ) async {
      await pumpFace(tester, timedFace(status: 'starting'));

      final status = tester.getRect(find.text('starting'));
      final digits = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is SevenSegmentPainter,
        ),
      );
      expect(status.bottom, lessThanOrEqualTo(digits.top));
      expect(status.center.dx, closeTo(digits.center.dx, 0.5));
      expect(find.text('25'), findsOneWidget);
    });

    testWidgets('fades its status out as the ring lights', (tester) async {
      await pumpFace(tester, timedFace(status: 'starting'));
      double opacity() => tester
          .widget<Opacity>(
            find.ancestor(
              of: find.text('starting'),
              matching: find.byType(Opacity),
            ),
          )
          .opacity;

      expect(opacity(), 0.75);

      lit.value = 1;
      await tester.pump();

      expect(opacity(), 0);
    });

    testWidgets('when paused, keeps its status in full and dims its digits', (
      tester,
    ) async {
      await pumpFace(
        tester,
        FaceWidget(
          label: '25',
          size: _size,
          ringColor: _red,
          time: const Duration(minutes: 25),
          ringLit: lit,
          status: 'paused',
          phase: const FaceCounting(paused: true),
        ),
      );
      final scheme = Theme.of(tester.element(find.byType(FaceWidget)))
          .colorScheme;

      expect(find.text('paused'), findsOneWidget);
      expect(
        find.ancestor(of: find.text('paused'), matching: find.byType(Opacity)),
        findsNothing,
      );
      final digits = painterOf<SevenSegmentPainter>(tester).color;
      expect(digits.a, lessThan(scheme.onSurface.a));
    });
  });

  group('in the last minute of a countdown', () {
    /// A 25-minute face counting down with [time] left, unless [paused].
    FaceWidget lastMinute(
      ValueListenable<double> lit,
      Duration time, {
      bool paused = false,
    }) => FaceWidget(
      label: '25',
      size: _size,
      ringColor: _red,
      time: time,
      ringLit: lit,
      phase: FaceCounting(paused: paused, lastMinute: true),
    );

    double digitsWidth(WidgetTester tester) => tester
        .getRect(
          find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.painter is SevenSegmentPainter,
          ),
        )
        .width;

    testWidgets('turns the ring warm', (tester) async {
      final lit = ValueNotifier<double>(42 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(tester, lastMinute(lit, const Duration(seconds: 42)));

      final ring = painterOf<SegmentRingPainter>(tester);
      expect(ring.color, AppTheme.lastMinuteRingColor);
      expect(ring.glowColor, AppTheme.lastMinuteGlowColor);
    });

    testWidgets('pulses its digits once each second', (tester) async {
      final lit = ValueNotifier<double>(42 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(tester, lastMinute(lit, const Duration(seconds: 42)));
      final rest = digitsWidth(tester);

      await tester.pump(AppTheme.lastMinutePulse ~/ 2);
      expect(digitsWidth(tester), greaterThan(rest * 1.03));
      await tester.pump(AppTheme.lastMinutePulse ~/ 2);
      expect(digitsWidth(tester), closeTo(rest, 0.01));

      await pumpFace(tester, lastMinute(lit, const Duration(seconds: 41)));
      await tester.pump(AppTheme.lastMinutePulse ~/ 2);
      expect(digitsWidth(tester), greaterThan(rest * 1.03));
    });

    testWidgets('pulses nothing while paused', (tester) async {
      final lit = ValueNotifier<double>(42 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(
        tester,
        lastMinute(lit, const Duration(seconds: 42), paused: true),
      );
      final rest = digitsWidth(tester);

      await tester.pump(AppTheme.lastMinutePulse ~/ 2);

      expect(digitsWidth(tester), rest);
      expect(painterOf<SegmentRingPainter>(tester).glow, isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  testWidgets('glows the ring with a 1.2 s pulse while counting down', (
    tester,
  ) async {
    final lit = ValueNotifier<double>(0.5);
    addTearDown(lit.dispose);
    await pumpFace(
      tester,
      FaceWidget(
        label: '25',
        size: _size,
        ringColor: _red,
        time: const Duration(minutes: 12, seconds: 30),
        ringLit: lit,
        phase: const FaceCounting(),
      ),
    );

    await tester.pump(const Duration(milliseconds: 300));
    expect(painterOf<SegmentRingPainter>(tester).glow, closeTo(0.25, 0.01));
    await tester.pump(const Duration(milliseconds: 900));
    expect(painterOf<SegmentRingPainter>(tester).glow, closeTo(0, 0.01));
  });

  group('with Reduce Motion on, a face counting down', () {
    setUp(() {
      TestWidgetsFlutterBinding
          .instance
          .platformDispatcher
          .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    });
    tearDown(
      () => TestWidgetsFlutterBinding.instance.platformDispatcher
          .clearAccessibilityFeaturesTestValue(),
    );

    /// A 25-minute face counting down with [time] left.
    FaceWidget countingDown(ValueListenable<double> lit, Duration time) =>
        FaceWidget(
          label: '25',
          size: _size,
          ringColor: _red,
          time: time,
          ringLit: lit,
          phase: FaceCounting(lastMinute: time <= AppTheme.lastMinute),
        );

    testWidgets('does not pulse its ring', (tester) async {
      final lit = ValueNotifier<double>(0.5);
      addTearDown(lit.dispose);
      await pumpFace(
        tester,
        countingDown(lit, const Duration(minutes: 12, seconds: 30)),
      );

      await tester.pump(const Duration(milliseconds: 300));

      expect(painterOf<SegmentRingPainter>(tester).glow, isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('does not pulse its digits in the last minute, though the '
        'ring still turns warm', (tester) async {
      final lit = ValueNotifier<double>(42 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(tester, countingDown(lit, const Duration(seconds: 42)));
      final digits = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is SevenSegmentPainter,
      );
      final rest = tester.getRect(digits).width;

      await pumpFace(tester, countingDown(lit, const Duration(seconds: 41)));
      await tester.pump(AppTheme.lastMinutePulse ~/ 2);

      expect(tester.getRect(digits).width, rest);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(
        painterOf<SegmentRingPainter>(tester).color,
        AppTheme.lastMinuteRingColor,
      );
    });
  });
}
