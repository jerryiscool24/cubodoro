import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

/// The task line (#55): while a focus face runs with a plan, the current
/// task's name shows under the countdown and the status reads "session N
/// of M". Break faces and days with no plan show neither.
void main() {
  late FakeClock clock;
  late MockSharedPreferencesAsync prefs;

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
  });

  /// Plans [titles] for today, each estimated at two sessions, in order.
  Future<void> plan(List<String> titles) async {
    final tasks = TaskRepository(database: deviceDatabase(prefs), clock: clock);
    for (final title in titles) {
      await tasks.addTask(testNow, title: title, estimate: 2);
    }
  }

  /// Moves the clock on by [duration] and draws a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Opens the cube, swipes by [by] to the face labelled [label] and lets
  /// its session start.
  Future<void> runFace(WidgetTester tester, Offset by, String label) async {
    await tester.pumpApp(clock: clock, prefs: prefs);
    await swipe(tester, by);
    expectFrontFace(label);
    await elapse(tester, TimerArming.duration);
  }

  /// Runs the 25-minute focus face.
  Future<void> runFocus(WidgetTester tester) =>
      runFace(tester, const Offset(0, -120), '25');

  testWidgets('a running focus face shows the current task and its '
      'session', (tester) async {
    await plan(['Write report', 'Email Sam']);

    await runFocus(tester);

    expect(find.text('Write report'), findsOneWidget);
    expect(find.text('session 1 of 2'), findsOneWidget);
    expect(find.text('Email Sam'), findsNothing);
  });

  testWidgets('the session stays fully shown as the session runs', (
    tester,
  ) async {
    await plan(['Write report']);
    await runFocus(tester);

    await elapse(tester, const Duration(minutes: 12));

    final faded = tester.widgetList<Opacity>(
      find.ancestor(
        of: find.text('session 1 of 2'),
        matching: find.byType(Opacity),
      ),
    );
    expect(faded.map((opacity) => opacity.opacity), everyElement(1));
  });

  testWidgets('a paused focus face keeps the task and says "paused"', (
    tester,
  ) async {
    await plan(['Write report']);
    await runFocus(tester);

    await tester.tap(find.text('25'));
    await tester.pump();

    expect(find.text('Write report'), findsOneWidget);
    expect(find.text('paused'), findsOneWidget);
  });

  testWidgets('a task name past 20 characters is cut with "…"', (tester) async {
    await plan(['Refactor the session repository']);

    await runFocus(tester);

    expect(find.text('Refactor the session…'), findsOneWidget);
    expect(find.text('Refactor the session repository'), findsNothing);
  });

  testWidgets('a running break face shows no task', (tester) async {
    await plan(['Write report']);

    await runFace(tester, const Offset(-120, 0), '5');

    expect(find.text('Write report'), findsNothing);
    expect(find.textContaining('session'), findsNothing);
  });

  testWidgets('a running focus face shows no task with no plan', (
    tester,
  ) async {
    await runFocus(tester);

    expect(find.textContaining('session'), findsNothing);
    expect(digitsOn(tester, '25'), '25:00');
  });
}
