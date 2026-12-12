import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

void main() {
  late MockSharedPreferencesAsync prefs;
  late SettingsRepository repository;

  setUp(() {
    prefs = MockSharedPreferencesAsync();
    repository = SettingsRepository(prefs: prefs);
  });

  group('auto cycle', () {
    test('is on when nothing is stored', () async {
      when(() => prefs.getBool(any())).thenAnswer((_) async => null);

      expect(await repository.loadAutoCycle(), isTrue);
    });

    test('is off once stored off', () async {
      when(() => prefs.getBool('autoCycle')).thenAnswer((_) async => false);

      expect(await repository.loadAutoCycle(), isFalse);
    });

    test('falls back to on when storage fails', () async {
      when(() => prefs.getBool('autoCycle'))
          .thenThrow(PlatformException(code: 'io'));

      expect(await repository.loadAutoCycle(), isTrue);
    });

    test('is stored when saved', () async {
      when(() => prefs.setBool(any(), any())).thenAnswer((_) async {});

      await repository.saveAutoCycle(false);

      verify(() => prefs.setBool('autoCycle', false)).called(1);
    });
  });

  group('daily goal', () {
    test('is 8 when nothing is stored', () async {
      when(() => prefs.getInt(any())).thenAnswer((_) async => null);

      expect(await repository.loadDailyGoal(), 8);
    });

    test('is the stored goal once stored', () async {
      when(() => prefs.getInt('dailyGoal')).thenAnswer((_) async => 5);

      expect(await repository.loadDailyGoal(), 5);
    });

    test('falls back to 8 when a stored goal is out of range', () async {
      when(() => prefs.getInt('dailyGoal')).thenAnswer((_) async => 0);
      expect(await repository.loadDailyGoal(), 8);

      when(() => prefs.getInt('dailyGoal')).thenAnswer((_) async => 17);
      expect(await repository.loadDailyGoal(), 8);
    });

    test('falls back to 8 when storage fails', () async {
      when(() => prefs.getInt('dailyGoal'))
          .thenThrow(PlatformException(code: 'io'));

      expect(await repository.loadDailyGoal(), 8);
    });

    test('is stored when saved within 1 to 16', () async {
      when(() => prefs.setInt(any(), any())).thenAnswer((_) async {});

      await repository.saveDailyGoal(1);
      await repository.saveDailyGoal(16);

      verify(() => prefs.setInt('dailyGoal', 1)).called(1);
      verify(() => prefs.setInt('dailyGoal', 16)).called(1);
    });

    test('refuses to save a goal outside 1 to 16', () async {
      expect(() => repository.saveDailyGoal(0), throwsArgumentError);
      expect(() => repository.saveDailyGoal(17), throwsArgumentError);
      verifyNever(() => prefs.setInt(any(), any()));
    });
  });
}
