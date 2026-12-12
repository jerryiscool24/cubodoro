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
      when(
        () => prefs.getBool('autoCycle'),
      ).thenThrow(PlatformException(code: 'io'));

      expect(await repository.loadAutoCycle(), isTrue);
    });

    test('is stored when saved', () async {
      when(() => prefs.setBool(any(), any())).thenAnswer((_) async {});

      await repository.saveAutoCycle(false);

      verify(() => prefs.setBool('autoCycle', false)).called(1);
    });
  });
}
