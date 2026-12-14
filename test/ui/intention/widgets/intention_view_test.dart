import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/shown_today_repository.dart';
import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';

/// Today's intention (#49): up to three tasks, each with a title of up to
/// 40 characters and an estimate of 1 to 4 Pomodoros, saved as they are
/// edited.
void main() {
  late MockSharedPreferencesAsync prefs;

  // The daily quote (#53) was already shown today, so the app opens on the
  // intention.
  setUp(
    () => prefs = memoryPrefs({
      ShownTodayRepository.keyFor(DailyScreen.quote): localDateKey(testNow),
    }),
  );

  /// Launches the app for the first time today, on Today's intention.
  Future<void> openIntention(WidgetTester tester) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs,
      openOnCube: false,
    );
    expect(find.byType(IntentionView), findsOneWidget);
  }

  /// Today's tasks as saved, as (title, estimate), read after the app is
  /// closed.
  Future<List<(String, int)>> savedTasks(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    final plan = await tester.runAsync(
      () => PlanRepository(database: deviceDatabase(prefs)).planOn(testNow),
    );
    return [for (final task in plan!.tasks) (task.title, task.estimate)];
  }

  Future<void> addTask(WidgetTester tester, String title) async {
    await tester.enterText(find.widgetWithText(TextField, 'New task'), title);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
  }

  /// The tomato setting the estimate of the task titled [title] to
  /// [count].
  Finder tomato(String title, int count) => find.descendant(
    of: find.ancestor(
      of: find.widgetWithText(TextField, title),
      matching: find.byKey(const ValueKey('intention-task')),
    ),
    matching: find.byTooltip(count == 1 ? '1 Pomodoro' : '$count Pomodoros'),
  );

  testWidgets('a task is added with an estimate of one Pomodoro', (
    tester,
  ) async {
    await openIntention(tester);

    await addTask(tester, 'Write the report');

    expect(find.widgetWithText(TextField, 'Write the report'), findsOneWidget);
    expect(await savedTasks(tester), [('Write the report', 1)]);
  });

  testWidgets('tapping the third tomato estimates three Pomodoros', (
    tester,
  ) async {
    await openIntention(tester);
    await addTask(tester, 'Write the report');

    await tester.tap(tomato('Write the report', 3));
    await tester.pumpAndSettle();

    expect(await savedTasks(tester), [('Write the report', 3)]);
  });

  testWidgets('a title is saved as it is edited', (tester) async {
    await openIntention(tester);
    await addTask(tester, 'Draft');

    await tester.enterText(
      find.widgetWithText(TextField, 'Draft'),
      'Final draft',
    );
    await tester.pumpAndSettle();

    expect(await savedTasks(tester), [('Final draft', 1)]);
  });

  testWidgets('a title cleared and left shows its saved title again', (
    tester,
  ) async {
    await openIntention(tester);
    await addTask(tester, 'Draft');

    await tester.enterText(find.widgetWithText(TextField, 'Draft'), '   ');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextField, 'New task'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Draft'), findsOneWidget);
    expect(await savedTasks(tester), [('Draft', 1)]);
  });

  testWidgets('a removed task is gone', (tester) async {
    await openIntention(tester);
    await addTask(tester, 'One');
    await addTask(tester, 'Two');

    await tester.tap(find.byTooltip('Remove One'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'One'), findsNothing);
    expect(find.widgetWithText(TextField, 'Two'), findsOneWidget);
    expect(await savedTasks(tester), [('Two', 1)]);
  });

  testWidgets('a title stops at 40 characters', (tester) async {
    await openIntention(tester);

    await addTask(tester, 'a' * 45);

    expect(find.widgetWithText(TextField, 'a' * 40), findsOneWidget);
    expect(await savedTasks(tester), [('a' * 40, 1)]);
  });

  testWidgets('no more than three tasks can be added', (tester) async {
    await openIntention(tester);
    for (final title in ['One', 'Two', 'Three']) {
      await addTask(tester, title);
    }

    expect(find.widgetWithText(TextField, 'New task'), findsNothing);
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('Start focusing saves the plan and goes to the cube', (
    tester,
  ) async {
    await openIntention(tester);
    await addTask(tester, 'Write the report');

    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();

    expect(find.byType(CubeView), findsOneWidget);
    expect(await savedTasks(tester), [('Write the report', 1)]);
  });

  testWidgets('Start focusing goes to the cube with nothing planned', (
    tester,
  ) async {
    await openIntention(tester);

    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();

    expect(find.byType(CubeView), findsOneWidget);
    expect(await savedTasks(tester), isEmpty);
  });

  testWidgets('Skip goes to the cube without a plan', (tester) async {
    await openIntention(tester);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.byType(CubeView), findsOneWidget);
    expect(await savedTasks(tester), isEmpty);
  });

  group('for a screen reader', () {
    testWidgets('the fields are labelled', (tester) async {
      final semantics = tester.ensureSemantics();
      await openIntention(tester);
      await addTask(tester, 'Write the report');

      expect(
        tester.getSemantics(find.widgetWithText(TextField, 'Write the report')),
        isSemantics(label: 'Task 1', value: 'Write the report'),
      );
      expect(
        tester.getSemantics(find.widgetWithText(TextField, 'New task')),
        isSemantics(label: 'New task', isTextField: true),
      );
      semantics.dispose();
    });

    testWidgets('the estimate is an adjustable control', (tester) async {
      final semantics = tester.ensureSemantics();
      await openIntention(tester);
      await addTask(tester, 'Write the report');
      final estimate = find.bySemanticsLabel('Estimate for Write the report');

      expect(
        tester.getSemantics(estimate),
        isSemantics(
          label: 'Estimate for Write the report',
          value: '1 Pomodoro',
          increasedValue: '2 Pomodoros',
          hasIncreaseAction: true,
          hasDecreaseAction: false,
        ),
      );

      tester.semantics.performAction(
        find.semantics.byLabel('Estimate for Write the report'),
        SemanticsAction.increase,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(estimate),
        isSemantics(
          value: '2 Pomodoros',
          increasedValue: '3 Pomodoros',
          decreasedValue: '1 Pomodoro',
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
      semantics.dispose();
      expect(await savedTasks(tester), [('Write the report', 2)]);
    });
  });

  testWidgets('the screen scales with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openIntention(tester);
    await addTask(tester, 'A long task title of many words');

    await tester.scrollUntilVisible(
      find.text('Start focusing'),
      100,
      scrollable: find.byType(Scrollable).first,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Skip'), findsOneWidget);
  });
}
