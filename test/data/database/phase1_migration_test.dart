import 'dart:convert';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

/// A Phase 1 user updating to Phase 2 (#44): their faces, auto cycle and
/// daily goal move from the preferences into the database, silently.
void main() {
  /// How Phase 1 stored an edited third face: JSON under `faces`.
  const phase1Faces =
      '[{"slot":"third","minutes":50,"label":"Deep work", '
      '"ringColor":4293673082,"kind":"focus"}]';
  final deepWork = Face.defaults[2].copyWith(
    minutes: 50,
    label: 'Deep work',
    ringColor: 0xFFEC407A,
  );

  /// A Phase 1 install that edited a face, turned auto cycle off and set a
  /// goal of 5.
  MockSharedPreferencesAsync phase1Prefs() =>
      memoryPrefs({'faces': phase1Faces, 'autoCycle': false, 'dailyGoal': 5});

  /// Launches the app's storage over [prefs], as on a device update or a
  /// later launch.
  Future<
    ({List<Face> faces, bool autoCycle, int goal, DatabaseService database})
  >
  launch(MockSharedPreferencesAsync prefs) async {
    final database = deviceDatabase(prefs);
    addTearDown(database.close);
    final settings = SettingsRepository(database: database);
    return (
      faces: await FacesRepository(database: database).loadFaces(),
      autoCycle: await settings.loadAutoCycle(),
      goal: await settings.loadDailyGoal(),
      database: database,
    );
  }

  test('keeps the faces, auto cycle and goal of a Phase 1 user', () async {
    final app = await launch(phase1Prefs());

    expect(app.faces, [
      ...Face.defaults.take(2),
      deepWork,
      ...Face.defaults.skip(3),
    ]);
    expect(app.autoCycle, isFalse);
    expect(app.goal, 5);
  });

  test('backs up the raw Phase 1 preferences', () async {
    final prefs = phase1Prefs();

    await launch(prefs);

    final backup = await prefs.getString(Phase1Backup.key);
    expect(jsonDecode(backup!), {
      'faces': phase1Faces,
      'autoCycle': false,
      'dailyGoal': 5,
    });
  });

  test(
    'a fresh install starts from the defaults and backs up nothing',
    () async {
      final prefs = memoryPrefs();

      final app = await launch(prefs);

      expect(app.faces, Face.defaults);
      expect(app.autoCycle, isTrue);
      expect(app.goal, 8);
      expect(await prefs.getString(Phase1Backup.key), isNull);
    },
  );

  test('migrates only once, keeping later changes', () async {
    final prefs = phase1Prefs();
    final first = await launch(prefs);
    final shorter = deepWork.copyWith(minutes: 40, kind: FaceKind.breakTime);
    await FacesRepository(database: first.database).saveFace(shorter);
    await SettingsRepository(database: first.database).saveDailyGoal(3);
    await first.database.close();

    final next = await launch(prefs);

    expect(next.faces[2], shorter);
    expect(next.goal, 3);
  });

  test('keeps the goal and auto cycle when the Phase 1 faces are corrupt, '
      'as Phase 1 did', () async {
    final app = await launch(
      memoryPrefs({'faces': '{not json', 'autoCycle': false, 'dailyGoal': 5}),
    );

    expect(app.faces, Face.defaults);
    expect(app.autoCycle, isFalse);
    expect(app.goal, 5);
  });

  test(
    'a Phase 1 goal outside 1 to 16 becomes 8, as Phase 1 read it',
    () async {
      final app = await launch(memoryPrefs({'dailyGoal': 40}));

      expect(app.goal, 8);
    },
  );

  group("today's count", () {
    /// How Phase 1 stored 3 rounds on 12 December 2026: JSON under
    /// `dailyStats`.
    const threeToday = '{"date":"2026-12-12","rounds":3}';

    /// The rounds the app counts on [day] after launching over [prefs].
    Future<int> roundsOn(DateTime day, MockSharedPreferencesAsync prefs) async {
      final app = await launch(prefs);
      return await SessionRepository(
        database: app.database,
        clock: FakeClock(day),
      ).completedFocusRoundsToday();
    }

    test('is kept for a user who updates mid-day', () async {
      expect(
        await roundsOn(testNow, memoryPrefs({'dailyStats': threeToday})),
        3,
      );
    });

    test('becomes completed focus records of 0 planned seconds', () async {
      final app = await launch(memoryPrefs({'dailyStats': threeToday}));

      final records = await SessionRepository(
        database: app.database,
        clock: FakeClock(testNow),
      ).recordsRead(testNow);
      expect(records, hasLength(3));
      for (final record in records) {
        expect(record.outcome, SessionOutcome.completed);
        expect(record.kind, FaceKind.focus);
        expect(record.planned, Duration.zero);
        expect(record.slot, FaceSlot.third, reason: 'the first focus face');
      }
    });

    test('stays on the day Phase 1 counted it', () async {
      final prefs = memoryPrefs({'dailyStats': threeToday});

      expect(await roundsOn(DateTime(2026, 12, 13, 9), prefs), 0);
    });

    test('counts on the first focus face the user has', () async {
      const thirdIsBreak =
          '[{"slot":"third","minutes":10,"label":"Rest",'
          '"ringColor":4293673082,"kind":"breakTime"}]';
      final prefs = memoryPrefs({
        'faces': thirdIsBreak,
        'dailyStats': threeToday,
      });

      expect(await roundsOn(testNow, prefs), 3);
    });

    test('is backed up raw', () async {
      final prefs = memoryPrefs({'dailyStats': threeToday});

      await launch(prefs);

      final backup = await prefs.getString(Phase1Backup.key);
      expect(jsonDecode(backup!), {'dailyStats': threeToday});
    });

    test('is migrated only once', () async {
      final prefs = memoryPrefs({'dailyStats': threeToday});
      await (await launch(prefs)).database.close();

      expect(await roundsOn(testNow, prefs), 3);
    });

    test('a corrupt count migrates no rounds', () async {
      expect(
        await roundsOn(testNow, memoryPrefs({'dailyStats': '{not json'})),
        0,
      );
    });
  });

  group('when migrating fails', () {
    test('loads the defaults, then migrates on the next launch', () async {
      final prefs = phase1Prefs();
      when(() => prefs.getInt(any())).thenThrow(PlatformException(code: 'io'));

      final failed = await launch(prefs);
      expect(failed.faces, Face.defaults);
      expect(failed.autoCycle, isTrue);
      expect(failed.goal, 8);
      await failed.database.close();

      when(() => prefs.getInt('dailyGoal')).thenAnswer((_) async => 5);
      final retried = await launch(prefs);
      expect(retried.faces[2], deepWork);
      expect(retried.autoCycle, isFalse);
      expect(retried.goal, 5);
    });

    test('migrates nothing until the backup is written', () async {
      final prefs = phase1Prefs();
      when(() => prefs.setString(any(), any()))
          .thenThrow(PlatformException(code: 'io'));

      final failed = await launch(prefs);
      expect(failed.faces, Face.defaults);
      expect(failed.goal, 8);
      await failed.database.close();

      when(() => prefs.setString(any(), any())).thenAnswer((_) async {});
      final retried = await launch(prefs);
      expect(retried.faces[2], deepWork);
      expect(retried.goal, 5);
    });
  });
}
