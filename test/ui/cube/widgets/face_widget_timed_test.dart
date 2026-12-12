import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'face_widget_harness.dart';

void main() {
  group('a timed duration face', () {
    late ValueNotifier<double> lit;

    setUp(() => lit = ValueNotifier<double>(0.25));
    tearDown(() => lit.dispose());

    FaceWidget timedFace({String? status}) => FaceWidget(
      label: '25',
      size: faceSize,
      ringColor: faceRed,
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
        findPainter<SegmentRingPainter>(),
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
      final digits = tester.getRect(findPainter<SevenSegmentPainter>());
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
          size: faceSize,
          ringColor: faceRed,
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
      size: faceSize,
      ringColor: faceRed,
      time: time,
      ringLit: lit,
      phase: FaceCounting(paused: paused, lastMinute: true),
    );

    double digitsWidth(WidgetTester tester) =>
        tester.getRect(findPainter<SevenSegmentPainter>()).width;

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

    testWidgets('weighs the ring down, paused too, so the last minute '
        'shows by more than colour', (tester) async {
      final lit = ValueNotifier<double>(42 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(
        tester,
        FaceWidget(
          label: '25',
          size: faceSize,
          ringColor: faceRed,
          time: const Duration(minutes: 1, seconds: 1),
          ringLit: lit,
          phase: const FaceCounting(),
        ),
      );
      expect(painterOf<SegmentRingPainter>(tester).weight, 1);

      await pumpFace(
        tester,
        lastMinute(lit, const Duration(seconds: 42), paused: true),
      );
      expect(
        painterOf<SegmentRingPainter>(tester).weight,
        AppTheme.lastMinuteRingWeight,
      );
      expect(AppTheme.lastMinuteRingWeight, greaterThan(1));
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
        size: faceSize,
        ringColor: faceRed,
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

  group('with Reduce Motion on, a face', () {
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
          size: faceSize,
          ringColor: faceRed,
          time: time,
          ringLit: lit,
          phase: FaceCounting(lastMinute: time <= AppTheme.lastMinute),
        );

    testWidgets('counting down does not pulse its ring', (tester) async {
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

    testWidgets('counting down does not pulse its digits in the last '
        'minute, though the ring still turns warm', (tester) async {
      final lit = ValueNotifier<double>(42 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(tester, countingDown(lit, const Duration(seconds: 42)));
      final digits = findPainter<SevenSegmentPainter>();
      final rest = tester.getRect(digits).width;

      await pumpFace(tester, countingDown(lit, const Duration(seconds: 41)));
      await tester.pump(AppTheme.lastMinutePulse ~/ 2);

      expect(tester.getRect(digits).width, rest);
      expect(tester.binding.hasScheduledFrame, isFalse);
      final ring = painterOf<SegmentRingPainter>(tester);
      expect(ring.color, AppTheme.lastMinuteRingColor);
      expect(ring.weight, AppTheme.lastMinuteRingWeight);
    });

    testWidgets('that has finished refills its ring without a burst', (
      tester,
    ) async {
      final finish = ValueNotifier<double>(0.5);
      addTearDown(finish.dispose);
      await pumpFace(
        tester,
        FaceWidget(
          label: '25',
          size: faceSize,
          ringColor: faceRed,
          time: Duration.zero,
          phase: FaceFinishing(finish),
        ),
      );

      final ring = painterOf<SegmentRingPainter>(tester);
      expect(ring.lit, 0.5);
      expect(ring.burst, 1, reason: 'no burst spreading out');
    });
  });
}
