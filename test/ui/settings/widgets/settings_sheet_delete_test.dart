import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/shown_today_repository.dart';
import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:cubodoro/ui/quote/widgets/quote_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/helpers.dart';

/// The settings sheet's Delete all data (#59): asked twice, it wipes the
/// database and the preferences and returns the app to the launch gate as
/// on a fresh install.
void main() {
  /// A preference that only a used install has.
  const leftoverKey = 'leftover';

  /// A used install: the daily screens already shown today, a Walk break
  /// face in the second slot, a goal of 5 and one focus round today.
  Future<MockSharedPreferencesAsync> usedInstall(WidgetTester tester) async {
    final today = localDateKey(testNow);
    final prefs = memoryPrefs({
      for (final screen in DailyScreen.values)
        ShownTodayRepository.keyFor(screen): today,
      leftoverKey: 'kept',
    });
    await tester.runAsync(() async {
      final database = deviceDatabase(prefs);
      await FacesRepository(database: database).saveFace(
        const Face(
          slot: FaceSlot.second,
          minutes: 10,
          label: 'Walk',
          ringColor: 0xFF66BB6A,
          kind: FaceKind.breakTime,
        ),
      );
      await SettingsRepository(database: database).saveDailyGoal(5);
      await SessionRepository(
        database: database,
        clock: FakeClock(testNow),
      ).record(
        SessionRecord(
          slot: FaceSlot.third,
          kind: FaceKind.focus,
          startedAt: testNow.subtract(const Duration(minutes: 30)),
          endedAt: testNow.subtract(const Duration(minutes: 5)),
          planned: const Duration(minutes: 25),
          outcome: SessionOutcome.completed,
        ),
      );
    });
    return prefs;
  }

  /// Lets work on SQLite, which runs outside fake time, finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  /// Boots the used install over [prefs] and opens the settings sheet from
  /// the Clock face.
  Future<void> openSettings(
    WidgetTester tester,
    MockSharedPreferencesAsync prefs,
  ) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs,
      openOnCube: false,
    );
    await settle(tester);
    await tester.longPress(find.byType(CubeView));
    await tester.pumpAndSettle();
  }

  Future<void> tapDelete(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Delete all data'));
    await tester.tap(find.text('Delete all data'));
    await tester.pumpAndSettle();
  }

  CubeViewModel cube(WidgetTester tester) =>
      tester.element(find.byType(CubeView)).read<CubeViewModel>();

  /// Expects the used install's data and preferences untouched.
  Future<void> expectKept(
    WidgetTester tester,
    MockSharedPreferencesAsync prefs,
  ) async {
    expect(find.byType(CubeView), findsOneWidget);
    expect(find.text('5 rounds'), findsOneWidget);
    expect(cube(tester).faceIn(FaceSlot.second)?.label, 'Walk');
    expect(cube(tester).today.roundsToday, 1);
    expect(await prefs.getString(leftoverKey), 'kept');
  }

  testWidgets('asks first whether to delete all data', (tester) async {
    final prefs = await usedInstall(tester);
    await openSettings(tester, prefs);

    await tapDelete(tester);

    expect(find.text('Delete all data?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('cancelling the first question changes nothing', (tester) async {
    final prefs = await usedInstall(tester);
    await openSettings(tester, prefs);

    await tapDelete(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);

    expect(find.text('Delete all data?'), findsNothing);
    await expectKept(tester, prefs);
  });

  testWidgets('asks again, naming what will be lost and suggesting an '
      'export', (tester) async {
    final prefs = await usedInstall(tester);
    await openSettings(tester, prefs);

    await tapDelete(tester);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Delete everything?'), findsOneWidget);
    expect(
      find.textContaining('tasks, plans, session history, faces and settings'),
      findsOneWidget,
    );
    expect(find.textContaining('Export'), findsWidgets);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('cancelling the second question changes nothing', (tester) async {
    final prefs = await usedInstall(tester);
    await openSettings(tester, prefs);

    await tapDelete(tester);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await settle(tester);

    expect(find.text('Delete everything?'), findsNothing);
    await expectKept(tester, prefs);
  });

  testWidgets('confirming twice returns to the launch gate as on a fresh '
      'install', (tester) async {
    final prefs = await usedInstall(tester);
    await openSettings(tester, prefs);

    await tapDelete(tester);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await settle(tester);

    expect(find.byType(QuoteView), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(IntentionView), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await settle(tester);

    expect(find.byType(CubeView), findsOneWidget);
    expect(cube(tester).faceIn(FaceSlot.second)?.label, isNot('Walk'));
    expect(cube(tester).today.roundsToday, 0);
    expect(cube(tester).today.fixedGoal, 8);
    expect(await prefs.getString(leftoverKey), isNull);
  });
}
