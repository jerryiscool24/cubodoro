import 'package:cubodoro/data/repositories/shown_today_repository.dart';
import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';

/// The Clock face's dots follow today's plan (#51).
void main() {
  late MockSharedPreferencesAsync prefs;

  // The daily quote (#53) was already shown today, so the app opens on the
  // intention.
  setUp(
    () => prefs = memoryPrefs({
      ShownTodayRepository.keyFor(DailyScreen.quote): localDateKey(testNow),
    }),
  );

  /// The goal the Clock face's dots are drawn for.
  int dotsGoal(WidgetTester tester) {
    final dots = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is DailyDotsPainter,
      ),
    );
    return (dots.painter! as DailyDotsPainter).goal;
  }

  Future<void> addTask(WidgetTester tester, String title) async {
    await tester.enterText(find.widgetWithText(TextField, 'New task'), title);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
  }

  Future<void> estimate(WidgetTester tester, String title, int count) async {
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.widgetWithText(TextField, title),
          matching: find.byKey(const ValueKey('intention-task')),
        ),
        matching: find.byTooltip(
          count == 1 ? '1 Pomodoro' : '$count Pomodoros',
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a plan of 2 + 3 shows 5 dots', (tester) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs,
      openOnCube: false,
    );
    await addTask(tester, 'Write');
    await estimate(tester, 'Write', 2);
    await addTask(tester, 'Review');
    await estimate(tester, 'Review', 3);

    await tester.tap(find.text('Start focusing'));
    await tester.pumpAndSettle();

    expect(find.byType(CubeView), findsOneWidget);
    expect(dotsGoal(tester), 5);
  });

  testWidgets('an estimate changed over the cube updates the dots live', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);
    await tester.pumpAndSettle();
    expect(dotsGoal(tester), 8);

    final navigator = Navigator.of(tester.element(find.byType(CubeView)));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => IntentionView(onDone: navigator.pop),
      ),
    );
    await tester.pumpAndSettle();
    await addTask(tester, 'Write');
    await estimate(tester, 'Write', 2);
    await addTask(tester, 'Review');
    await estimate(tester, 'Review', 3);
    await estimate(tester, 'Review', 4);

    navigator.pop();
    await tester.pumpAndSettle();

    expect(dotsGoal(tester), 6);
  });

  testWidgets('with no plan the dots show the fixed goal', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);
    await tester.pumpAndSettle();

    expect(dotsGoal(tester), 8);
  });
}
