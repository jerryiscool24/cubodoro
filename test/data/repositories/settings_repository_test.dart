import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseService database;
  late SettingsRepository repository;

  setUp(() {
    database = DatabaseService.inMemory();
    repository = SettingsRepository(database: database);
  });

  tearDown(() => database.close());

  /// A repository over the same database, as after a restart.
  SettingsRepository restarted() => SettingsRepository(database: database);

  group('auto cycle', () {
    test('is on on an empty database', () async {
      expect(await repository.loadAutoCycle(), isTrue);
    });

    test('stays off after a restart once saved off', () async {
      await repository.saveAutoCycle(false);

      expect(await restarted().loadAutoCycle(), isFalse);
    });

    test('is on again once saved on', () async {
      await repository.saveAutoCycle(false);
      await repository.saveAutoCycle(true);

      expect(await restarted().loadAutoCycle(), isTrue);
    });

    test('falls back to on when the database fails', () async {
      await repository.saveAutoCycle(false);
      await database.close();

      expect(await repository.loadAutoCycle(), isTrue);
    });
  });

  group('daily goal', () {
    test('is 8 on an empty database', () async {
      expect(await repository.loadDailyGoal(), 8);
    });

    test('is kept after a restart when saved within 1 to 16', () async {
      await repository.saveDailyGoal(1);
      expect(await restarted().loadDailyGoal(), 1);

      await repository.saveDailyGoal(16);
      expect(await restarted().loadDailyGoal(), 16);
    });

    test('refuses to save a goal outside 1 to 16, storing nothing', () async {
      await repository.saveDailyGoal(5);

      expect(() => repository.saveDailyGoal(0), throwsArgumentError);
      expect(() => repository.saveDailyGoal(17), throwsArgumentError);
      expect(await restarted().loadDailyGoal(), 5);
    });

    test('falls back to 8 when the database fails', () async {
      await repository.saveDailyGoal(5);
      await database.close();

      expect(await repository.loadDailyGoal(), 8);
    });
  });

  group('allow list', () {
    const list = AllowList(selection: 'b64', count: 3);

    test('is none until the user picked one', () async {
      expect(await repository.loadAllowList(), isNull);
    });

    test('is kept after a restart, and gone once cleared', () async {
      await repository.saveAllowList(list);
      expect(await restarted().loadAllowList(), list);

      await repository.saveAllowList(null);
      expect(await restarted().loadAllowList(), isNull);
    });

    test('is none when it is unreadable or the database fails', () async {
      await database.putSetting('focusLockAllowList', '{"count":3}');
      expect(await repository.loadAllowList(), isNull);

      await database.putSetting('focusLockAllowList', 'b64');
      expect(await repository.loadAllowList(), isNull);

      await repository.saveAllowList(list);
      await database.close();
      expect(await repository.loadAllowList(), isNull);
    });
  });
}
