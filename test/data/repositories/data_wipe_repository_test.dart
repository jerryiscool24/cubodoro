import 'dart:convert';

import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/data/repositories/backup_repository.dart';
import 'package:cubodoro/data/repositories/data_wipe_repository.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../helpers/helpers.dart';

/// Delete all data (#59): the database and the preferences are wiped, as
/// on a fresh install, or, if the database fails, nothing is.
void main() {
  late Database storage;
  late DatabaseService database;
  late MockSharedPreferencesAsync prefs;
  late DataWipeRepository repository;

  const walk = Face(
    slot: FaceSlot.second,
    minutes: 10,
    label: 'Walk',
    ringColor: 0xFF66BB6A,
    kind: FaceKind.breakTime,
  );

  setUp(() {
    storage = sqlite3.openInMemory();
    database = DatabaseService(
      NativeDatabase.opened(storage, closeUnderlyingOnClose: false),
    );
    prefs = memoryPrefs({'shownOn.quote': '2026-12-12'});
    repository = DataWipeRepository(database: database, prefs: prefs);
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
    storage.close();
  });

  /// A used install: an edited face, a goal of 5, a plan with a task and
  /// one focus round today.
  Future<void> seedUsedInstall() async {
    await FacesRepository(database: database).saveFace(walk);
    await SettingsRepository(database: database).saveDailyGoal(5);
    await seedTables(storage, (db) async {
      await db
          .into(db.plans)
          .insert(
            PlansCompanion.insert(date: '2026-12-12', createdAt: testNow),
          );
      await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              planDate: '2026-12-12',
              order: 1,
              title: 'Write',
              estimate: 2,
              status: 'open',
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
        startedAt: testNow.subtract(const Duration(minutes: 25)),
        endedAt: testNow,
        planned: const Duration(minutes: 25),
        outcome: SessionOutcome.completed,
      ),
    );
  }

  /// Every table of [over] as a backup would hold it.
  Future<Map<String, Object?>> tablesOf(DatabaseService over) async {
    final file = await BackupRepository(
      database: over,
      clock: FakeClock(testNow),
    ).exportFile();
    return jsonDecode(utf8.decode(file.bytes)) as Map<String, Object?>;
  }

  test('leaves every table empty at the current schema, ready for new '
      'data', () async {
    await seedUsedInstall();

    expect(await repository.deleteAll(), isA<AllDataDeleted>());

    expect(await tablesOf(database), {
      'app': 'cubodoro',
      'schemaVersion': 1,
      'faces': <Object?>[],
      'plans': <Object?>[],
      'tasks': <Object?>[],
      'sessions': <Object?>[],
      'settings': <Object?>[],
    });
    expect(storage.userVersion, 1);
    final settings = SettingsRepository(database: database);
    await settings.saveDailyGoal(4);
    expect(await settings.loadDailyGoal(), 4);
  });

  test('clears the preferences', () async {
    expect(await repository.deleteAll(), isA<AllDataDeleted>());

    expect(await prefs.getString('shownOn.quote'), isNull);
  });

  test('tells listeners the data was deleted', () async {
    final deleted = <void>[];
    repository.deleted.listen(deleted.add);

    await repository.deleteAll();
    await pumpEventQueue();

    expect(deleted, hasLength(1));
  });

  test('whose database step fails keeps the data and the preferences, '
      'without telling listeners', () async {
    await seedUsedInstall();
    final before = await tablesOf(database);
    final failing = DataWipeRepository(
      database: _FailingDelete(storage),
      prefs: prefs,
    );
    addTearDown(failing.dispose);
    final deleted = <void>[];
    failing.deleted.listen(deleted.add);

    expect(await failing.deleteAll(), isA<DeleteAllFailed>());
    await pumpEventQueue();

    expect(await tablesOf(database), before);
    expect(await prefs.getString('shownOn.quote'), '2026-12-12');
    expect(deleted, isEmpty);
  });

  test('never lets Phase 1 values left in the preferences migrate into the '
      'emptied database', () async {
    // A Phase 1 phone, migrated on its first open, whose preferences then
    // fail to clear.
    final phone = memoryPrefs({
      Phase1Keys.faces: jsonEncode([
        {
          'slot': 'third',
          'minutes': 45,
          'label': 'Deep',
          'ringColor': 0xFF0000FF,
          'kind': 'focus',
        },
      ]),
    });
    when(() => phone.clear(allowList: any(named: 'allowList')))
        .thenThrow(StateError('disk full'));
    final device = deviceDatabase(phone);
    expect(await device.faces(), hasLength(1));

    final result = await DataWipeRepository(
      database: device,
      prefs: phone,
    ).deleteAll();
    await device.close();

    expect(result, isA<DeleteAllFailed>());
    // After a restart, the Phase 1 faces do not come back.
    final restarted = deviceDatabase(phone);
    addTearDown(restarted.close);
    expect(await restarted.faces(), isEmpty);
  });
}

/// A database over `storage` whose delete always fails.
class _FailingDelete extends DatabaseService {
  new(Database storage)
    : super(NativeDatabase.opened(storage, closeUnderlyingOnClose: false));

  @override
  Future<void> deleteAll() => Future.error(StateError('disk full'));
}
