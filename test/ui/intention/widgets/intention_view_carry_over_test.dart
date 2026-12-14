import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';

/// Carry-over on Today's intention (#52): yesterday's open tasks are
/// offered, and one tap adds one to today.
void main() {
  late MockSharedPreferencesAsync prefs;
  final yesterday = testNow.subtract(const Duration(days: 1));

  setUp(() => prefs = memoryPrefs());

  /// Opens Today's intention on the local day of [now], past the daily
  /// quote.
  Future<void> openIntention(WidgetTester tester, DateTime now) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpApp(
      clock: FakeClock(now),
      prefs: prefs,
      openOnCube: false,
    );
    // Each day opens on the daily quote (#53) first.
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(IntentionView), findsOneWidget);
  }

  Future<void> addTask(WidgetTester tester, String title) async {
    await tester.enterText(find.widgetWithText(TextField, 'New task'), title);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
  }

  /// Plans [titles] yesterday, the first estimated at three Pomodoros, and
  /// leaves them open.
  Future<void> planYesterday(WidgetTester tester, List<String> titles) async {
    await openIntention(tester, yesterday);
    for (final title in titles) {
      await addTask(tester, title);
    }
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.widgetWithText(TextField, titles.first),
          matching: find.byKey(const ValueKey('intention-task')),
        ),
        matching: find.byTooltip('3 Pomodoros'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder offer(String title) => find.widgetWithText(ListTile, title);

  /// The tasks of the local day of [day] as saved, read after the app is
  /// closed.
  Future<List<Task>> savedTasks(WidgetTester tester, DateTime day) async {
    await tester.pumpWidget(const SizedBox());
    final plan = await tester.runAsync(
      () => PlanRepository(database: deviceDatabase(prefs)).planOn(day),
    );
    return plan!.tasks;
  }

  testWidgets("yesterday's open tasks are offered with what is left", (
    tester,
  ) async {
    await planYesterday(tester, ['Write', 'Review']);

    await openIntention(tester, testNow);

    expect(find.text('From earlier days'), findsOneWidget);
    expect(
      find.descendant(of: offer('Write'), matching: find.text('3 Pomodoros')),
      findsOneWidget,
    );
    expect(offer('Review'), findsOneWidget);
  });

  testWidgets('tapping a carry-over adds it to today', (tester) async {
    await planYesterday(tester, ['Write', 'Review']);
    await openIntention(tester, testNow);

    await tester.tap(offer('Write'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Write'), findsOneWidget);
    expect(offer('Write'), findsNothing);
    expect(offer('Review'), findsOneWidget);
    final today = await savedTasks(tester, testNow);
    expect(
      [for (final t in today) (t.title, t.estimate, t.carriedFrom)],
      [('Write', 3, '2026-12-11')],
    );
    expect(
      [for (final t in await savedTasks(tester, yesterday)) t.status],
      [TaskStatus.carried, TaskStatus.open],
    );
  });

  testWidgets('nothing is offered once today holds three tasks', (
    tester,
  ) async {
    await planYesterday(tester, ['Write']);
    await openIntention(tester, testNow);

    for (final title in ['One', 'Two', 'Three']) {
      await addTask(tester, title);
    }

    expect(find.text('From earlier days'), findsNothing);
    expect(offer('Write'), findsNothing);
  });

  testWidgets('with nothing open from earlier days, nothing is offered', (
    tester,
  ) async {
    await openIntention(tester, testNow);

    expect(find.text('From earlier days'), findsNothing);
  });
}
