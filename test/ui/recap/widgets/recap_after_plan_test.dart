import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/recap/widgets/recap_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import '../../cube/widgets/cube_view_finders.dart';

/// The day recap opening on its own (#58): when the check-in marks the
/// last open task of today's plan done, the recap opens once the cube has
/// rolled to the break.
void main() {
  late FakeClock clock;
  late MockSharedPreferencesAsync prefs;

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
  });

  /// Plans [titles] for today, each estimated at one session, in order.
  Future<void> plan(List<String> titles) async {
    final tasks = TaskRepository(database: deviceDatabase(prefs), clock: clock);
    for (final title in titles) {
      await tasks.addTask(testNow, title: title);
    }
  }

  /// Moves the clock on by [duration] and draws a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Opens the cube and runs the 25-minute focus face to its end.
  Future<void> finishFocus(WidgetTester tester) async {
    await tester.pumpApp(clock: clock, prefs: prefs);
    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 25));
    await tester.pumpUntilCubeRests();
  }

  /// Answers the check-in with [answer] and lets the cube roll and settle.
  Future<void> answer(WidgetTester tester, String answer) async {
    await tester.tap(find.text(answer));
    await tester.pumpUntilCubeRests();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('finishing the last planned task opens the recap with '
      "the day's figures", (tester) async {
    final semantics = tester.ensureSemantics();
    await plan(['Write report']);
    await finishFocus(tester);

    await answer(tester, 'Done');

    expect(find.byType(RecapView), findsOneWidget);
    expect(find.bySemanticsLabel('1 of 1 task done'), findsOneWidget);
    expect(find.bySemanticsLabel('1 Pomodoro completed'), findsOneWidget);
    expect(find.bySemanticsLabel('25 focus minutes'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('opens only once the cube has rolled to the break', (
    tester,
  ) async {
    await plan(['Write report']);
    await finishFocus(tester);

    await tester.tap(find.text('Done'));
    await tester.pump();

    expect(find.byType(RecapView), findsNothing);
    await tester.pumpUntilCubeRests();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RecapView), findsOneWidget);
  });

  testWidgets('finishing a task with others still open does not open it', (
    tester,
  ) async {
    await plan(['Write report', 'Email Sam']);
    await finishFocus(tester);

    await answer(tester, 'Done');

    expect(find.byType(RecapView), findsNothing);
    expectFrontFace('5');
  });

  testWidgets('Keep going on the last task does not open it', (tester) async {
    await plan(['Write report']);
    await finishFocus(tester);

    await answer(tester, 'Keep going');

    expect(find.byType(RecapView), findsNothing);
  });
}
