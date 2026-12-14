import 'dart:convert';
import 'dart:typed_data';

import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/data/repositories/backup_repository.dart';
import 'package:cubodoro/data/repositories/face_save_result.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../helpers/helpers.dart';

void main() {
  late Database storage;
  late DatabaseService database;
  late FakeClock clock;
  late BackupRepository repository;

  setUp(() {
    storage = sqlite3.openInMemory();
    database = DatabaseService(
      NativeDatabase.opened(storage, closeUnderlyingOnClose: false),
    );
    clock = FakeClock(testNow);
    repository = BackupRepository(
      database: database,
      prefs: emptyPrefs(),
      clock: clock,
    );
  });

  tearDown(() async {
    await database.close();
    storage.close();
  });

  Map<String, Object?> jsonOf(FileData file) =>
      jsonDecode(utf8.decode(file.bytes)) as Map<String, Object?>;

  group('export', () {
    test('is named after the local date on the clock', () async {
      clock.setTo(DateTime(2026, 12, 31, 23, 59));
      expect(
        (await repository.exportFile()).name,
        'cubodoro-backup-2026-12-31.json',
      );

      clock.setTo(DateTime(2027, 1, 5, 0, 1));
      expect(
        (await repository.exportFile()).name,
        'cubodoro-backup-2027-01-05.json',
      );
    });

    test(
      'of an empty database has the schema version and empty tables',
      () async {
        final file = await repository.exportFile();

        expect(jsonOf(file), {
          'app': 'cubodoro',
          'schemaVersion': 1,
          'faces': <Object?>[],
          'plans': <Object?>[],
          'tasks': <Object?>[],
          'sessions': <Object?>[],
          'settings': <Object?>[],
        });
      },
    );

    test('holds every row of every table', () async {
      await FacesRepository(database: database).saveFace(
        const Face(
          slot: FaceSlot.third,
          minutes: 30,
          label: 'Write',
          ringColor: 0xFFAB47BC,
          kind: FaceKind.focus,
        ),
      );
      final settings = SettingsRepository(database: database);
      await settings.saveDailyGoal(6);
      await settings.saveAutoCycle(false);
      await seedTables(storage, (db) async {
        await db
            .into(db.plans)
            .insert(
              PlansCompanion.insert(
                date: '2026-12-12',
                createdAt: DateTime.utc(2026, 12, 12, 7, 30),
              ),
            );
        await db
            .into(db.tasks)
            .insert(
              TasksCompanion.insert(
                planDate: '2026-12-12',
                order: 1,
                title: 'Draft the report',
                estimate: 2,
                status: 'open',
                carriedFrom: const Value('2026-12-11'),
              ),
            );
      });
      final log = SessionRepository(database: database, clock: clock);
      await log.record(
        SessionRecord(
          slot: FaceSlot.first,
          kind: FaceKind.focus,
          taskId: 1,
          startedAt: DateTime.utc(2026, 12, 12, 8),
          endedAt: DateTime.utc(2026, 12, 12, 8, 30),
          planned: const Duration(minutes: 30),
          outcome: SessionOutcome.completed,
        ),
      );
      await log.record(
        SessionRecord(
          slot: FaceSlot.first,
          kind: FaceKind.breakTime,
          startedAt: DateTime.utc(2026, 12, 12, 8, 35),
          endedAt: DateTime.utc(2026, 12, 12, 8, 40),
          planned: const Duration(minutes: 30),
          outcome: SessionOutcome.stopped,
        ),
      );

      final file = await repository.exportFile();

      expect(jsonOf(file), {
        'app': 'cubodoro',
        'schemaVersion': 1,
        'faces': [
          {
            'id': 1,
            'position': 3,
            'kind': 'focus',
            'minutes': 30,
            'label': 'Write',
            'ringColor': 0xFFAB47BC,
          },
        ],
        'plans': [
          {'date': '2026-12-12', 'createdAt': '2026-12-12T07:30:00.000Z'},
        ],
        'tasks': [
          {
            'id': 1,
            'planDate': '2026-12-12',
            'order': 1,
            'title': 'Draft the report',
            'estimate': 2,
            'status': 'open',
            'carriedFrom': '2026-12-11',
          },
        ],
        'sessions': [
          {
            'id': 1,
            'faceId': 1,
            'kind': 'focus',
            'taskId': 1,
            'startedAt': '2026-12-12T08:00:00.000Z',
            'endedAt': '2026-12-12T08:30:00.000Z',
            'plannedSeconds': 1800,
            'outcome': 'completed',
          },
          {
            'id': 2,
            'faceId': 1,
            'kind': 'break',
            'taskId': null,
            'startedAt': '2026-12-12T08:35:00.000Z',
            'endedAt': '2026-12-12T08:40:00.000Z',
            'plannedSeconds': 1800,
            'outcome': 'stopped',
          },
        ],
        'settings': [
          {'key': 'autoCycle', 'value': 'false'},
          {'key': 'dailyGoal', 'value': '6'},
        ],
      });
    });
  });

  group('import', () {
    late Database otherStorage;
    late DatabaseService other;
    late BackupRepository otherRepository;

    setUp(() {
      otherStorage = sqlite3.openInMemory();
      other = DatabaseService(
        NativeDatabase.opened(otherStorage, closeUnderlyingOnClose: false),
      );
      otherRepository = BackupRepository(
        database: other,
        prefs: emptyPrefs(),
        clock: clock,
      );
    });

    tearDown(() async {
      await other.close();
      otherStorage.close();
    });

    /// Imports [file] through [into], expecting it to be a backup.
    Future<void> importInto(BackupRepository into, FileData file) async {
      final backup = into.check(file);
      expect(backup, isA<Backup>());
      expect(await into.restore(backup as Backup), RestoreResult.restored);
    }

    test(
      'of an export over a full year of data gives back equal data',
      () async {
        await seedFakeYear(database, storage);
        final exported = await repository.exportFile();

        await importInto(otherRepository, exported);

        final reexported = await otherRepository.exportFile();
        expect(jsonOf(reexported), jsonOf(exported));
        expect((jsonOf(exported)['sessions']! as List).length, 365 * 7);
      },
    );

    /// A backup file holding [json].
    FileData fileOf(Object? json) =>
        FileData(name: 'backup.json', bytes: utf8.encode(jsonEncode(json)));

    /// A version 1 backup holding one break face in the second slot.
    Map<String, Object?> walkBackup() => {
      'app': 'cubodoro',
      'schemaVersion': 1,
      'faces': [
        {
          'id': 7,
          'position': 2,
          'kind': 'break',
          'minutes': 10,
          'label': 'Walk',
          'ringColor': 0xFF2BB5A8,
        },
      ],
      'plans': <Object?>[],
      'tasks': <Object?>[],
      'sessions': [
        {
          'id': 3,
          'faceId': 1,
          'kind': 'break',
          'taskId': null,
          'startedAt': '2026-12-12T08:00:00.000Z',
          'endedAt': '2026-12-12T08:25:00.000Z',
          'plannedSeconds': 1500,
          'outcome': 'completed',
        },
      ],
      'settings': [
        {'key': 'dailyGoal', 'value': '3'},
      ],
    };

    test('replaces all the data that was there', () async {
      await seedFakeYear(database, storage);

      await importInto(repository, fileOf(walkBackup()));

      final now = jsonOf(await repository.exportFile());
      expect(now..remove('app'), walkBackup()..remove('app'));
      expect(await database.faces(), [
        const Face(
          slot: FaceSlot.second,
          minutes: 10,
          label: 'Walk',
          ringColor: 0xFF2BB5A8,
          kind: FaceKind.breakTime,
        ),
      ]);
    });

    test('tells whoever shows the data that it was replaced', () async {
      final restores = <void>[];
      repository.replaced.listen(restores.add);

      await importInto(repository, fileOf(walkBackup()));
      await pumpEventQueue();

      expect(restores, hasLength(1));
    });

    test('refuses a backup from a newer schema, saying which', () async {
      final check = repository.check(
        fileOf(walkBackup()..['schemaVersion'] = 2),
      );

      expect(check, isA<NewerBackup>());
      expect((check as NewerBackup).schemaVersion, 2);
    });

    test(
      'says a failing database failed, not that the backup is damaged',
      () async {
        final check = repository.check(fileOf(walkBackup()));
        final restores = <void>[];
        repository.replaced.listen(restores.add);
        await database.close();

        expect(await repository.restore(check as Backup), RestoreResult.failed);
        await pumpEventQueue();
        expect(restores, isEmpty);
      },
    );

    test('reads a backup of its own schema version', () {
      expect(database.canRestore(1), isTrue);
      expect(database.canRestore(0), isFalse);
      expect(database.canRestore(2), isFalse);
    });

    test('refuses an older backup it has no upgrade for, saying which', () {
      // A later build, at schema 3, that can no longer read schema 1.
      final later = MockDatabaseService();
      when(() => later.schemaVersion).thenReturn(3);
      when(() => later.canRestore(any())).thenReturn(false);
      when(() => later.canRestore(2)).thenReturn(true);
      final laterRepository = BackupRepository(
        database: later,
        prefs: emptyPrefs(),
        clock: clock,
      );

      final check = laterRepository.check(fileOf(walkBackup()));

      expect(check, isA<OlderBackup>());
      expect((check as OlderBackup).schemaVersion, 1);
      expect(
        laterRepository.check(fileOf(walkBackup()..['schemaVersion'] = 2)),
        isA<Backup>(),
      );
    });

    group('refuses as not a backup', () {
      final cases = <String, List<int>>{
        'a file that is not JSON': utf8.encode('{"app": "cubodoro", '),
        'a file that is not UTF-8': [0xFF, 0xFE, 0x00],
        'a JSON list': utf8.encode('[]'),
        'another app’s JSON': utf8.encode(
          jsonEncode(walkBackup()..['app'] = 'tomatoes'),
        ),
        'a backup with no schema version': utf8.encode(
          jsonEncode(walkBackup()..remove('schemaVersion')),
        ),
        'a backup of schema version 0': utf8.encode(
          jsonEncode(walkBackup()..['schemaVersion'] = 0),
        ),
        'a backup missing a table': utf8.encode(
          jsonEncode(walkBackup()..remove('sessions')),
        ),
        'a backup whose table is not a list': utf8.encode(
          jsonEncode(walkBackup()..['faces'] = {'id': 1}),
        ),
        'a backup whose row is not an object': utf8.encode(
          jsonEncode(walkBackup()..['settings'] = ['dailyGoal']),
        ),
      };
      for (final MapEntry(key: name, value: bytes) in cases.entries) {
        test(name, () {
          expect(
            repository.check(
              FileData(name: 'x.json', bytes: Uint8List.fromList(bytes)),
            ),
            isA<NotABackup>(),
          );
        });
      }
    });

    group('of a damaged backup changes nothing', () {
      final cases = <String, Map<String, Object?> Function()>{
        'a row missing a field': () => walkBackup()
          ..['faces'] = [
            {'id': 7, 'position': 2, 'kind': 'break', 'minutes': 10},
          ],
        'a field of the wrong type': () => walkBackup()
          ..['settings'] = [
            {'key': 'dailyGoal', 'value': 3},
          ],
        'a value out of range': () => walkBackup()
          ..['faces'] = [
            {
              'id': 7,
              'position': 9,
              'kind': 'break',
              'minutes': 10,
              'label': 'Walk',
              'ringColor': 0,
            },
          ],
        'a task of a plan that is not there': () => walkBackup()
          ..['tasks'] = [
            {
              'id': 1,
              'planDate': '2026-12-12',
              'order': 1,
              'title': 'Read',
              'estimate': 1,
              'status': 'open',
              'carriedFrom': null,
            },
          ],
        'an unknown session outcome': () => walkBackup()
          ..['sessions'] = [
            {
              ...(walkBackup()['sessions']! as List).single
                  as Map<String, Object?>,
              'outcome': 'abandoned',
            },
          ],
        'a session that is neither focus nor a break': () =>
            walkBackup()
              ..['sessions'] = [
                {
                  ...(walkBackup()['sessions']! as List).single
                      as Map<String, Object?>,
                  'kind': 'clock',
                },
              ],
        'a session missing its kind': () => walkBackup()
          ..['sessions'] = [
            {
              ...(walkBackup()['sessions']! as List).single
                  as Map<String, Object?>,
            }..remove('kind'),
          ],
        'two rows with one id': () => walkBackup()
          ..['settings'] = [
            {'key': 'dailyGoal', 'value': '3'},
            {'key': 'dailyGoal', 'value': '4'},
          ],
      };
      for (final MapEntry(key: name, value: backup) in cases.entries) {
        test(name, () async {
          await seedFakeYear(database, storage);
          final before = jsonOf(await repository.exportFile());
          final restores = <void>[];
          repository.replaced.listen(restores.add);

          final check = repository.check(fileOf(backup()));

          expect(check, isA<Backup>());
          expect(
            await repository.restore(check as Backup),
            RestoreResult.damaged,
          );
          expect(jsonOf(await repository.exportFile()), before);
          await pumpEventQueue();
          expect(restores, isEmpty);
        });
      }
    });

    test('keeps this phone from migrating Phase 1 data again', () async {
      // A Phase 1 phone, migrated on its first open.
      final prefs = memoryPrefs({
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
      final phone = deviceDatabase(prefs);
      final phoneRepository = BackupRepository(
        database: phone,
        prefs: emptyPrefs(),
        clock: clock,
      );
      expect(await phone.faces(), hasLength(1));
      // A backup from a phone that never ran Phase 1.
      final backup = walkBackup()..['faces'] = <Object?>[];

      await importInto(phoneRepository, fileOf(backup));
      await phone.close();

      // After a restart, the Phase 1 faces do not come back.
      final restarted = deviceDatabase(prefs);
      addTearDown(restarted.close);
      expect(await restarted.faces(), isEmpty);
      expect(await restarted.setting('dailyGoal'), '3');
    });
  });

  group('delete all', () {
    test('leaves every table empty at the current schema, ready for new '
        'data', () async {
      await seedFakeYear(database, storage);

      expect(await repository.deleteAll(), isTrue);

      expect(jsonOf(await repository.exportFile()), {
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
      final prefs = memoryPrefs({'shownOn.quote': '2026-12-12'});
      final deleting = BackupRepository(
        database: database,
        prefs: prefs,
        clock: clock,
      );

      expect(await deleting.deleteAll(), isTrue);

      expect(await prefs.getString('shownOn.quote'), isNull);
    });

    test('tells listeners the data was replaced and deleted', () async {
      final replaced = <void>[];
      final deleted = <void>[];
      repository.replaced.listen(replaced.add);
      repository.deleted.listen(deleted.add);

      await repository.deleteAll();
      await pumpEventQueue();

      expect(replaced, hasLength(1));
      expect(deleted, hasLength(1));
    });

    test('that fails says so, without telling listeners', () async {
      final deleted = <void>[];
      repository.deleted.listen(deleted.add);
      await database.close();

      expect(await repository.deleteAll(), isFalse);
      await pumpEventQueue();

      expect(deleted, isEmpty);
    });
  });
}

/// Fills every table of [database], over [storage], with a year of
/// plausible data: five edited faces, settings, a plan of three tasks a day
/// and seven session records a day, of every outcome.
///
/// Faces, settings and session records go through their repositories;
/// plans and tasks, which no repository writes yet, straight into [storage].
Future<void> seedFakeYear(DatabaseService database, Database storage) async {
  final faces = FacesRepository(database: database);
  for (final slot in FaceSlot.values.skip(1)) {
    final saved = await faces.saveFace(
      Face(
        slot: slot,
        minutes: 5 * slot.index,
        label: 'Face ${slot.index}',
        ringColor: Face.palette[slot.index],
        kind: slot.index.isOdd ? FaceKind.focus : FaceKind.breakTime,
      ),
    );
    expect(saved, isA<FaceSaved>());
  }
  final settings = SettingsRepository(database: database);
  await settings.saveDailyGoal(7);
  await settings.saveAutoCycle(false);

  final firstDay = DateTime.utc(2025, 12, 13);
  await seedTables(storage, (db) async {
    await db.batch((batch) {
      for (var day = 0; day < 365; day++) {
        final start = firstDay.add(Duration(days: day, hours: 8));
        final date = start.toIso8601String().substring(0, 10);
        batch.insert(
          db.plans,
          PlansCompanion.insert(date: date, createdAt: start),
        );
        for (var order = 1; order <= 3; order++) {
          batch.insert(
            db.tasks,
            TasksCompanion.insert(
              planDate: date,
              order: order,
              title: 'Task $order of $date',
              estimate: order,
              status: const [
                'open',
                'done',
                'carried',
                'expired',
              ][(day + order) % 4],
              carriedFrom: Value(order == 3 && day > 0 ? 'earlier' : null),
            ),
          );
        }
      }
    });
  });

  final log = SessionRepository(database: database, clock: FakeClock(testNow));
  for (var day = 0; day < 365; day++) {
    final start = firstDay.add(Duration(days: day, hours: 8));
    for (var round = 0; round < 7; round++) {
      final startedAt = start.add(Duration(minutes: 35 * round));
      await log.record(
        SessionRecord(
          slot: round.isEven ? FaceSlot.first : FaceSlot.second,
          kind: round.isEven ? FaceKind.focus : FaceKind.breakTime,
          taskId: round.isEven ? day * 3 + 1 + round % 3 : null,
          startedAt: startedAt,
          endedAt: startedAt.add(const Duration(minutes: 25)),
          planned: Duration(seconds: round.isEven ? 1500 : 300),
          outcome: SessionOutcome.values[(day + round) % 4],
        ),
      );
    }
  }
}
