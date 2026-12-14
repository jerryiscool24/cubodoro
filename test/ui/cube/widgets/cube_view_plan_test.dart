import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/shown_today_repository.dart';
import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

/// The Plan button on the Clock face (#50): it reopens Today's intention
/// with today's tasks, any time that day.
void main() {
  late MockSharedPreferencesAsync prefs;

  // The daily quote (#53) was already shown today, so the app opens on the
  // intention.
  setUp(
    () => prefs = memoryPrefs({
      ShownTodayRepository.keyFor(DailyScreen.quote): localDateKey(testNow),
    }),
  );

  /// The Plan button, found as a screen reader names it.
  Finder planButton() => find.bySemanticsLabel("Plan today's tasks");

  /// Launches the app for the first time today and plans [titles] on
  /// Today's intention, then goes to the cube.
  Future<void> planThenGoToCube(
    WidgetTester tester,
    List<String> titles,
  ) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs,
      openOnCube: false,
    );
    for (final title in titles) {
      await tester.enterText(find.widgetWithText(TextField, 'New task'), title);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();
    expect(find.byType(CubeView), findsOneWidget);
  }

  /// Today's task titles as saved, read after the app is closed.
  Future<List<String>> savedTitles(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    final plan = await tester.runAsync(
      () => PlanRepository(database: deviceDatabase(prefs)).planOn(testNow),
    );
    return [for (final task in plan!.tasks) task.title];
  }

  testWidgets('Plan reopens the intention with the saved tasks, and an edit '
      'there is saved', (tester) async {
    final semantics = tester.ensureSemantics();
    await planThenGoToCube(tester, ['Draft']);

    await tester.tap(planButton());
    await tester.pumpAndSettle();

    expect(find.byType(IntentionView), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Draft'),
      'Final draft',
    );
    await tester.pumpAndSettle();
    semantics.dispose();
    expect(await savedTitles(tester), ['Final draft']);
  });

  testWidgets('closing the reopened intention returns to the cube', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await planThenGoToCube(tester, ['Draft']);
    await tester.tap(planButton());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();

    expect(find.byType(IntentionView), findsNothing);
    expect(find.byType(CubeView), findsOneWidget);
    expect(planButton(), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Plan is a 44 px touch target', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);

    final size = tester.getSize(planButton());
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
    semantics.dispose();
  });

  testWidgets('Plan is not there while a session runs on a duration face', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);

    await swipe(tester, const Offset(-120, 0));
    expectFrontFace('5');

    expect(planButton(), findsNothing);
    semantics.dispose();
  });
}
