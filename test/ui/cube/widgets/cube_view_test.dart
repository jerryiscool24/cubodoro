import 'dart:math' as math;

import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

void main() {
  testWidgets('a fresh install shows the Clock face first', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    expectFrontFace(clockLabel);
  });

  testWidgets('swiping flips the cube to a new front face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');

    await swipe(tester, const Offset(-120, 0));
    expectFrontFace('5');

    await swipe(tester, const Offset(0, 120));
    expectFrontFace(clockLabel);
  });

  testWidgets('a landed duration face shows its length in digits', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -120));
    await swipe(tester, const Offset(-120, 0));

    expect(digitsOn(tester, '5'), '05:00');
  });

  testWidgets('a landed duration face says whether it times focus or a '
      'break, not only by its colour', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');
    expect(find.text('focus'), findsOneWidget);
    expect(find.text('break'), findsNothing);

    await swipe(tester, const Offset(-120, 0));
    expectFrontFace('5');
    expect(find.text('break'), findsOneWidget);
    expect(find.text('focus'), findsNothing);
  });

  testWidgets('a tiny drag does not flip the cube', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -6));

    expectFrontFace(clockLabel);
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
      final label = allFaceLabels.singleWhere(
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
      final before = tester.getCenter(find.text(clockLabel));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(CubeView)),
      );
      await gesture.moveBy(const Offset(14, 0));
      await tester.pump();
      final turned = tester.getCenter(find.text(clockLabel));

      expect(turned.dx - before.dx, greaterThan(8), reason: 'swings right');
      expect(find.text('15'), findsOneWidget, reason: 'left face turns in');

      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(
        tester.getCenter(find.text(clockLabel)).dx,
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
      final clock = FakeClock(testNow);
      final prefs = emptyPrefs();
      skipDailyScreens(prefs, clock);
      await tester.pumpWidget(
        GestureDetector(
          onLongPress: () {},
          child: CubodoroApp(
            providers: buildProviders(
              clock: clock,
              haptics: FakeHaptics(),
              prefs: prefs,
              notifications: FakeNotifications(),
              alerts: FakeAlerts(),
            ),
          ),
        ),
      );
      await tester.pump(); // The launch gate opens on the cube.
      await tester.pumpUntilCubeRests();
      final before = tester.getCenter(find.text(clockLabel));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(CubeView)),
      );
      await gesture.moveBy(const Offset(14, 0));
      await tester.pump();

      expect(
        tester.getCenter(find.text(clockLabel)).dx,
        greaterThan(before.dx),
      );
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

      expectFrontFace(clockLabel);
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
            find.text(clockLabel).evaluate().isEmpty) {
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
