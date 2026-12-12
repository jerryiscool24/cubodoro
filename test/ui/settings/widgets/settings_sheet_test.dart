import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/settings/widgets/settings_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';
import '../../cube/widgets/cube_view_finders.dart';

/// App settings from the cube (#22): a long-press on the Clock face opens
/// a sheet with the auto cycle toggle and the daily goal.
void main() {
  /// Boots the app over [prefs] (as after a restart, if it was used
  /// before) and long-presses the Clock face.
  Future<void> openSettings(
    WidgetTester tester,
    MockSharedPreferencesAsync prefs,
  ) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);
    await tester.longPress(find.byType(CubeView));
    await tester.pumpAndSettle();
  }

  /// The daily goal the Clock face's dots are drawn against.
  int goalOnClockFace(WidgetTester tester) {
    final dots = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is DailyDotsPainter,
      ),
    );
    return (dots.painter! as DailyDotsPainter).goal;
  }

  bool autoCycleShown(WidgetTester tester) => tester
      .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Auto cycle'))
      .value;

  IconButton button(WidgetTester tester, String tooltip) =>
      tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip(tooltip),
          matching: find.byType(IconButton),
        ),
      );

  testWidgets('a long-press on the Clock face opens the settings sheet', (
    tester,
  ) async {
    await openSettings(tester, memoryPrefs());

    expect(find.byType(SettingsSheet), findsOneWidget);
    expect(find.text('Auto cycle'), findsOneWidget);
    expect(autoCycleShown(tester), isTrue);
    expect(find.text('Daily goal'), findsOneWidget);
    expect(find.text('8 rounds'), findsOneWidget);
  });

  testWidgets('a long-press on a duration face does not open settings', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    await swipe(tester, const Offset(-120, 0));

    await tester.longPress(find.byType(CubeView));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(SettingsSheet), findsNothing);
  });

  testWidgets('turning auto cycle off is kept after restart', (tester) async {
    final prefs = memoryPrefs();
    await openSettings(tester, prefs);

    await tester.tap(find.text('Auto cycle'));
    await tester.pumpAndSettle();
    expect(autoCycleShown(tester), isFalse);

    await openSettings(tester, prefs);
    expect(autoCycleShown(tester), isFalse);
  });

  testWidgets(
    'changing the goal updates the dots at once and is kept after restart',
    (tester) async {
      final prefs = memoryPrefs();
      await openSettings(tester, prefs);

      await tester.tap(find.byTooltip('More rounds'));
      await tester.pump();

      expect(find.text('9 rounds'), findsOneWidget);
      expect(goalOnClockFace(tester), 9);

      await tester.tap(find.byTooltip('Fewer rounds'));
      await tester.pump();
      await tester.tap(find.byTooltip('Fewer rounds'));
      await tester.pump();
      expect(goalOnClockFace(tester), 7);

      await openSettings(tester, prefs);
      expect(find.text('7 rounds'), findsOneWidget);
      expect(goalOnClockFace(tester), 7);
    },
  );

  testWidgets('the goal cannot go below 1 or above 16', (tester) async {
    await openSettings(
      tester,
      memoryPrefs({SettingsRepository.dailyGoalKey: 1}),
    );
    expect(find.text('1 round'), findsOneWidget);
    expect(button(tester, 'Fewer rounds').onPressed, isNull);

    await openSettings(
      tester,
      memoryPrefs({SettingsRepository.dailyGoalKey: 16}),
    );
    expect(find.text('16 rounds'), findsOneWidget);
    expect(button(tester, 'More rounds').onPressed, isNull);
    expect(button(tester, 'Fewer rounds').onPressed, isNotNull);
  });

  testWidgets('every sheet control meets the tap target and label guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await openSettings(tester, memoryPrefs());

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('the sheet text scales with the system text size', (
    tester,
  ) async {
    Future<double> headingHeight(double scale) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await openSettings(tester, memoryPrefs());
      return tester.getSize(find.text('Daily goal')).height;
    }

    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final normal = await headingHeight(1);
    final large = await headingHeight(2);

    expect(large, greaterThan(normal * 1.5));
  });
}
