import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

/// The timer on the cube screen: arming, counting down, pausing and
/// stopping, as the user sees and touches them.
void main() {
  testWidgets('offers no pause to a screen reader when nothing runs', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpApp(clock: FakeClock(testNow));

    expect(find.bySemanticsLabel(RegExp('Pause|Resume')), findsNothing);
    semantics.dispose();
  });

  group('landing on a duration face', () {
    late FakeClock clock;

    /// Lands on the 5-minute face.
    Future<void> landOnFiveMinutes(WidgetTester tester) async {
      clock = FakeClock(testNow);
      await tester.pumpApp(clock: clock);
      await swipe(tester, const Offset(-120, 0));
      expectFrontFace('5');
    }

    /// Moves the clock on by [duration] and draws a frame.
    Future<void> elapse(WidgetTester tester, Duration duration) async {
      clock.advance(duration);
      await tester.pump(const Duration(milliseconds: 16));
    }

    /// Moves the app through lifecycle [states] in order, as the platform
    /// would when it goes to or comes back from the background.
    void goThrough(WidgetTester tester, List<AppLifecycleState> states) {
      states.forEach(tester.binding.handleAppLifecycleStateChanged);
    }

    SegmentRingPainter ring(WidgetTester tester) =>
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.ancestor(
                      of: find.text('5'),
                      matching: find.byType(FaceWidget),
                    ),
                    matching: find.byWidgetPredicate(
                      (widget) =>
                          widget is CustomPaint &&
                          widget.painter is SegmentRingPainter,
                    ),
                  ),
                )
                .painter!
            as SegmentRingPainter;

    testWidgets('shows "starting" while the ring lights up', (tester) async {
      await landOnFiveMinutes(tester);
      expect(find.text('starting'), findsOneWidget);
      expect(ring(tester).lit, 0);

      await elapse(tester, const Duration(milliseconds: 750));

      expect(ring(tester).lit, 0.5);
    });

    testWidgets('then counts down with a draining ring', (tester) async {
      await landOnFiveMinutes(tester);

      await elapse(tester, const Duration(milliseconds: 1500));
      expect(find.text('starting'), findsNothing);
      expect(digitsOn(tester, '5'), '05:00');
      expect(ring(tester).lit, 1);

      await elapse(tester, const Duration(minutes: 1, seconds: 15));
      expect(digitsOn(tester, '5'), '03:45');
      expect(ring(tester).lit, 0.75);
    });

    testWidgets('freezes in the background and catches up on resume', (
      tester,
    ) async {
      await landOnFiveMinutes(tester);
      await elapse(tester, const Duration(milliseconds: 1500));

      goThrough(tester, const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      await elapse(tester, const Duration(minutes: 1));
      expect(digitsOn(tester, '5'), '05:00');

      goThrough(tester, const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pump();
      expect(digitsOn(tester, '5'), '04:00');
      expect(ring(tester).lit, 0.8);
    });

    testWidgets('flipping back to the Clock face cancels the arm', (
      tester,
    ) async {
      await landOnFiveMinutes(tester);
      clock.advance(const Duration(milliseconds: 1400));

      await swipe(tester, const Offset(120, 0));
      await elapse(tester, const Duration(seconds: 2));

      expectFrontFace(clockLabel);
      expect(find.text('starting'), findsNothing);
      await swipe(tester, const Offset(-120, 0));
      expect(digitsOn(tester, '5'), '05:00');
    });
  });

  group('a running session', () {
    late FakeClock clock;

    /// Lands on the 5-minute face and lets its session start.
    Future<void> runFiveMinutes(WidgetTester tester) async {
      clock = FakeClock(testNow);
      await tester.pumpApp(clock: clock);
      await swipe(tester, const Offset(-120, 0));
      clock.advance(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 16));
    }

    /// Moves the clock on by [duration] and draws a frame.
    Future<void> elapse(WidgetTester tester, Duration duration) async {
      clock.advance(duration);
      await tester.pump(const Duration(milliseconds: 16));
    }

    Future<void> tapCube(WidgetTester tester) async {
      await tester.tap(find.byType(CubeView));
      await tester.pump();
    }

    testWidgets('pauses when tapped, saying so and holding its time', (
      tester,
    ) async {
      await runFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1, seconds: 15));
      expect(find.text('paused'), findsNothing);

      await tapCube(tester);
      await elapse(tester, const Duration(minutes: 2));

      expect(find.text('paused'), findsOneWidget);
      expect(digitsOn(tester, '5'), '03:45');
    });

    testWidgets('resumes when tapped again', (tester) async {
      await runFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1, seconds: 15));
      await tapCube(tester);
      await elapse(tester, const Duration(minutes: 2));

      await tapCube(tester);
      await elapse(tester, const Duration(seconds: 45));

      expect(find.text('paused'), findsNothing);
      expect(digitsOn(tester, '5'), '03:00');
    });

    testWidgets('can be paused and resumed with a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await runFiveMinutes(tester);

      tester.semantics.tap(find.semantics.byLabel('Pause timer'));
      await tester.pump();
      expect(find.text('paused'), findsOneWidget);

      tester.semantics.tap(find.semantics.byLabel('Resume timer'));
      await tester.pump();
      expect(find.text('paused'), findsNothing);
      semantics.dispose();
    });

    testWidgets('stops when the cube flips to the Clock face', (tester) async {
      await runFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1));

      await swipe(tester, const Offset(120, 0));
      await elapse(tester, const Duration(minutes: 1));
      expectFrontFace(clockLabel);

      await swipe(tester, const Offset(-120, 0));
      expect(digitsOn(tester, '5'), '05:00');
      expect(find.text('starting'), findsOneWidget);
    });
  });
}
