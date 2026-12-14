import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:cubodoro/ui/quote/widgets/quote_view.dart';
import 'package:cubodoro/ui/recap/widgets/recap_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/helpers/helpers.dart';
import '../test/ui/cube/widgets/cube_view_finders.dart';

/// A whole day on a device (#60): plan, focus, check in, take the break,
/// and read the recap. CI runs it with the device's networking turned off,
/// so it proves the day needs no network.
///
/// The whole app runs through the real composition root and launch gate on
/// real frames, from a fresh install, with a [FakeClock] in place of the
/// system clock: the sessions are injected as jumps of the clock, so the
/// run takes seconds. Builds on the core loop test (#26).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('plan, focus, check in, take the break and read the recap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final clock = FakeClock(testNow);

    /// Moves the clock on by [duration] and draws a frame.
    Future<void> elapse(Duration duration) async {
      clock.advance(duration);
      await tester.pump(const Duration(milliseconds: 16));
    }

    // A fresh install opens on the daily quote, then Today's intention.
    await tester.pumpApp(clock: clock, prefs: memoryPrefs(), openOnCube: false);
    expect(find.byType(QuoteView), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Plan: one task, estimated at one Pomodoro.
    expect(find.byType(IntentionView), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'New task'),
      'Write report',
    );
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();
    expect(find.byType(CubeView), findsOneWidget);
    expectFrontFace(clockLabel);

    // Focus: flip to 25 and run it to the end.
    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');
    await elapse(TimerArming.duration);
    expect(digitsOn(tester, '25'), '25:00');
    await elapse(const Duration(minutes: 25));
    await tester.pumpUntilCubeRests();

    // Check in: the task is done. That was the last planned task, so once
    // the cube has rolled to the break the recap opens.
    expect(find.text('Done with Write report?'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpUntilCubeRests();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RecapView), findsOneWidget);
    expect(find.bySemanticsLabel('1 of 1 task done'), findsOneWidget);

    // Break: close the recap; the 5-minute break counts down to its end.
    // The arming break never lets the app settle, so frames are pumped.
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RecapView), findsNothing);
    expectFrontFace('5');
    await elapse(TimerArming.duration);
    expect(digitsOn(tester, '5'), '05:00');
    await elapse(const Duration(minutes: 5));
    await tester.pumpUntilCubeRests();
    expect(digitsOn(tester, '5'), '00:00');

    // Recap: back on the Clock face, the day's figures leave the break out.
    await swipe(tester, const Offset(0, 120));
    expectFrontFace(clockLabel);
    await tester.tap(find.text('Recap'));
    await tester.pumpAndSettle();
    expect(find.byType(RecapView), findsOneWidget);
    expect(find.bySemanticsLabel('1 of 1 task done'), findsOneWidget);
    expect(find.bySemanticsLabel('1 Pomodoro completed'), findsOneWidget);
    expect(find.bySemanticsLabel('25 focus minutes'), findsOneWidget);
    semantics.dispose();
  });
}
