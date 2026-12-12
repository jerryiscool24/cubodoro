import 'dart:convert';

import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The settings sheet's Data section (#46): Export hands all the app's data
/// to the share sheet as one dated JSON file.
void main() {
  /// Boots the app over [prefs] with [fileShare] and opens the settings
  /// sheet from the Clock face.
  Future<void> openSettings(
    WidgetTester tester,
    MockSharedPreferencesAsync prefs,
    FakeFileShareService fileShare,
  ) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs,
      fileShare: fileShare,
    );
    await tester.longPress(find.byType(CubeView));
    await tester.pumpAndSettle();
  }

  Future<void> tapExport(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Export'));
    await tester.tap(find.text('Export'));
    // The export reads SQLite outside fake time.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  testWidgets('says that deleting the app deletes the data', (tester) async {
    await openSettings(tester, memoryPrefs(), FakeFileShareService());

    await tester.ensureVisible(find.text('Deleting the app deletes your data'));
    expect(find.text('Data'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('Export shares a dated file holding all the data', (
    tester,
  ) async {
    final prefs = memoryPrefs();
    final fileShare = FakeFileShareService();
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
      await seedTables(await deviceStorage(prefs), (db) async {
        await db
            .into(db.plans)
            .insert(
              PlansCompanion.insert(
                date: '2026-12-12',
                createdAt: DateTime.utc(2026, 12, 12, 7),
              ),
            );
        await db
            .into(db.tasks)
            .insert(
              TasksCompanion.insert(
                planDate: '2026-12-12',
                order: 1,
                title: 'Read',
                estimate: 1,
                status: 'done',
              ),
            );
      });
      await SessionRepository(
        database: database,
        clock: FakeClock(testNow),
      ).record(
        SessionRecord(
          slot: FaceSlot.third,
          kind: FaceKind.focus,
          startedAt: DateTime.utc(2026, 12, 12, 7, 10),
          endedAt: DateTime.utc(2026, 12, 12, 7, 35),
          planned: const Duration(minutes: 25),
          outcome: SessionOutcome.completed,
        ),
      );
    });
    await openSettings(tester, prefs, fileShare);

    await tapExport(tester);

    final file = fileShare.shared.single;
    expect(file.name, 'cubodoro-backup-2026-12-12.json');
    final backup = jsonDecode(utf8.decode(file.bytes)) as Map<String, Object?>;
    expect(backup['schemaVersion'], 1);
    expect(backup['faces'], [
      {
        'id': 1,
        'position': 2,
        'kind': 'break',
        'minutes': 10,
        'label': 'Walk',
        'ringColor': 0xFF66BB6A,
      },
    ]);
    expect(
      backup['settings'],
      contains(equals({'key': 'dailyGoal', 'value': '5'})),
    );
    expect(backup['plans'], [
      {'date': '2026-12-12', 'createdAt': '2026-12-12T07:00:00.000Z'},
    ]);
    expect(backup['tasks'], [
      {
        'id': 1,
        'planDate': '2026-12-12',
        'order': 1,
        'title': 'Read',
        'estimate': 1,
        'status': 'done',
        'carriedFrom': null,
      },
    ]);
    expect(backup['sessions'], [
      {
        'id': 1,
        'faceId': 3,
        'kind': 'focus',
        'taskId': null,
        'startedAt': '2026-12-12T07:10:00.000Z',
        'endedAt': '2026-12-12T07:35:00.000Z',
        'plannedSeconds': 1500,
        'outcome': 'completed',
      },
    ]);
  });

  testWidgets('says so when the export cannot be shared', (tester) async {
    final fileShare = FakeFileShareService()
      ..shareError = Exception('no share sheet');
    await openSettings(tester, memoryPrefs(), fileShare);

    await tapExport(tester);

    expect(find.text("Couldn't export your data"), findsOneWidget);
  });
}
