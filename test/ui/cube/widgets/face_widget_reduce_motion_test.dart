import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'face_widget_harness.dart';

void main() {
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
