import 'dart:math' as math;

import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The label each face shows: the Clock face, then the default durations.
const _clock = 'Clock';
const List<String> _allLabels = [_clock, '5', '15', '25', '45', '60'];

void main() {
  Future<void> swipe(WidgetTester tester, Offset by) async {
    await tester.drag(find.byType(CubeView), by);
    await tester.pumpUntilCubeRests();
  }

  /// Fails unless [label] is the only face label on screen.
  void expectFrontFace(String label) {
    for (final other in _allLabels) {
      expect(
        find.text(other),
        other == label ? findsOneWidget : findsNothing,
        reason: 'front face should be "$label"',
      );
    }
  }

  testWidgets('a fresh install shows the Clock face first', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    expectFrontFace(_clock);
  });

  testWidgets('swiping flips the cube to a new front face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');

    await swipe(tester, const Offset(-120, 0));
    expectFrontFace('5');

    await swipe(tester, const Offset(0, 120));
    expectFrontFace(_clock);
  });

  testWidgets('a landed duration face shows its length in digits', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -120));
    await swipe(tester, const Offset(-120, 0));

    expect(digitsOn(tester, '5'), '05:00');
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

      expectFrontFace(_clock);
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

    testWidgets('stops when the cube flips to the Clock face', (tester) async {
      await runFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1));

      await swipe(tester, const Offset(120, 0));
      await elapse(tester, const Duration(minutes: 1));
      expectFrontFace(_clock);

      await swipe(tester, const Offset(-120, 0));
      expect(digitsOn(tester, '5'), '05:00');
      expect(find.text('starting'), findsOneWidget);
    });
  });

  testWidgets('a tiny drag does not flip the cube', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -6));

    expectFrontFace(_clock);
  });

  testWidgets('every landed face reads upright on screen', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    const swipes = [
      Offset(0, -120),
      Offset(-120, 0),
      Offset(0, 120),
      Offset(120, 0),
      Offset(0, 120),
      Offset(-120, 0),
      Offset(0, -120),
      Offset(0, -120),
      Offset(120, 0),
    ];

    for (final (index, by) in swipes.indexed) {
      await swipe(tester, by);
      final label = _allLabels.singleWhere(
        (text) => find.text(text).evaluate().isNotEmpty,
      );
      // Upright text has its own top-left corner up and to the left of its
      // bottom-right corner on screen, whatever 3D transform placed it.
      final topLeft = tester.getTopLeft(find.text(label));
      final bottomRight = tester.getBottomRight(find.text(label));
      expect(
        topLeft.dx < bottomRight.dx && topLeft.dy < bottomRight.dy,
        isTrue,
        reason:
            'after swipe ${index + 1}, "$label" is not upright '
            '($topLeft to $bottomRight)',
      );
    }
  });

  group('dragging', () {
    // The default 800×600 test screen gives a 480 px cube: a quarter-turn
    // is 377 px of drag, so 30% is 113 px.

    testWidgets('the cube follows the finger once it moves 12 px', (
      tester,
    ) async {
      await tester.pumpApp(clock: FakeClock(testNow));
      final before = tester.getCenter(find.text(_clock));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(CubeView)),
      );
      await gesture.moveBy(const Offset(14, 0));
      await tester.pump();
      final turned = tester.getCenter(find.text(_clock));

      expect(turned.dx - before.dx, greaterThan(8), reason: 'swings right');
      expect(find.text('15'), findsOneWidget, reason: 'left face turns in');

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(
        tester.getCenter(find.text(_clock)).dx,
        greaterThan(turned.dx + 30),
        reason: 'keeps tracking the finger',
      );
      await gesture.up();
      await tester.pumpUntilCubeRests();
    });

    testWidgets('turns from 12 px even when a long-press competes', (
      tester,
    ) async {
      // A press-and-hold recognizer (face editing, later) keeps the gesture
      // undecided until the finger moves its own 18 px slop; the cube's drag
      // must still win at the 12 px direction lock.
      await tester.pumpWidget(
        GestureDetector(
          onLongPress: () {},
          child: CubodoroApp(
            providers: buildProviders(
              clock: FakeClock(testNow),
              haptics: FakeHaptics(),
              prefs: emptyPrefs(),
              notifications: FakeNotifications(),
              alerts: FakeAlerts(),
            ),
          ),
        ),
      );
      await tester.pumpUntilCubeRests();
      final before = tester.getCenter(find.text(_clock));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(CubeView)),
      );
      await gesture.moveBy(const Offset(14, 0));
      await tester.pump();

      expect(tester.getCenter(find.text(_clock)).dx, greaterThan(before.dx));
      await gesture.up();
      await tester.pumpUntilCubeRests();
    });

    testWidgets('a slow drag past 30% of a quarter-turn flips', (tester) async {
      await tester.pumpApp(clock: FakeClock(testNow));

      await tester.timedDrag(
        find.byType(CubeView),
        const Offset(140, 0),
        const Duration(seconds: 2),
      );
      await tester.pumpUntilCubeRests();

      expectFrontFace('15');
    });

    testWidgets('a short slow drag springs back', (tester) async {
      await tester.pumpApp(clock: FakeClock(testNow));

      await tester.timedDrag(
        find.byType(CubeView),
        const Offset(0, -90),
        const Duration(seconds: 2),
      );
      await tester.pumpUntilCubeRests();

      expectFrontFace(_clock);
    });

    testWidgets('a short fast fling flips', (tester) async {
      await tester.pumpApp(clock: FakeClock(testNow));

      await tester.fling(find.byType(CubeView), const Offset(0, -40), 1500);
      await tester.pumpUntilCubeRests();

      expectFrontFace('25');
    });
  });

  group('landing', () {
    testWidgets('ticks the haptics once per flip', (tester) async {
      final haptics = FakeHaptics();
      await tester.pumpApp(clock: FakeClock(testNow), haptics: haptics);

      await swipe(tester, const Offset(0, -120));
      await swipe(tester, const Offset(-120, 0));
      await swipe(tester, const Offset(0, -20)); // springs back

      expect(haptics.lightTicks, 2);
    });

    testWidgets('squashes the landed face, then restores its size', (
      tester,
    ) async {
      await tester.pumpApp(clock: FakeClock(testNow));

      await tester.drag(find.byType(CubeView), const Offset(0, -120));
      var shortest = double.infinity;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final label = find.text('25');
        if (label.evaluate().isNotEmpty &&
            find.text(_clock).evaluate().isEmpty) {
          shortest = math.min(shortest, tester.getRect(label).height);
        }
      }
      await tester.pumpUntilCubeRests();
      final rest = tester.getRect(find.text('25')).height;

      expect(shortest, lessThan(rest * 0.97));
    });

    testWidgets('a swipe during the snap is ignored', (tester) async {
      await tester.pumpApp(clock: FakeClock(testNow));

      await tester.drag(find.byType(CubeView), const Offset(0, -120));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.drag(find.byType(CubeView), const Offset(-120, 0));
      await tester.pumpUntilCubeRests();

      expectFrontFace('25');
    });
  });
}

/// The digits shown on the face labelled [label].
String digitsOn(WidgetTester tester, String label) {
  final digits = tester.widget<CustomPaint>(
    find.descendant(
      of: find.ancestor(
        of: find.text(label),
        matching: find.byType(FaceWidget),
      ),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is SevenSegmentPainter,
      ),
    ),
  );
  return (digits.painter! as SevenSegmentPainter).text;
}
