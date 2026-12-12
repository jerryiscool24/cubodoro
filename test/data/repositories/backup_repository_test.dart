import 'dart:convert';

import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/backup_repository.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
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
    repository = BackupRepository(database: database, clock: clock);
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
      await database.putFace(
        const Face(
          slot: FaceSlot.third,
          minutes: 30,
          label: 'Write',
          ringColor: 0xFFFF6A3D,
          kind: FaceKind.focus,
        ),
      );
      await database.putSetting('dailyGoal', '6');
      await database.putSetting('autoCycle', 'false');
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
        await db
            .into(db.sessions)
            .insert(
              SessionsCompanion.insert(
                faceId: 1,
                taskId: const Value(1),
                startedAt: DateTime.utc(2026, 12, 12, 8),
                endedAt: DateTime.utc(2026, 12, 12, 8, 30),
                plannedSeconds: 1800,
                outcome: SessionOutcome.completed,
              ),
            );
        await db
            .into(db.sessions)
            .insert(
              SessionsCompanion.insert(
                faceId: 1,
                startedAt: DateTime.utc(2026, 12, 12, 8, 35),
                endedAt: DateTime.utc(2026, 12, 12, 8, 40),
                plannedSeconds: 1800,
                outcome: SessionOutcome.stopped,
              ),
            );
      });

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
            'ringColor': 0xFFFF6A3D,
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
            'taskId': 1,
            'startedAt': '2026-12-12T08:00:00.000Z',
            'endedAt': '2026-12-12T08:30:00.000Z',
            'plannedSeconds': 1800,
            'outcome': 'completed',
          },
          {
            'id': 2,
            'faceId': 1,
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
}
