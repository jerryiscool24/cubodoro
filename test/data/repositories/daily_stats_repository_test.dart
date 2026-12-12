import 'package:cubodoro/data/repositories/daily_stats_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

void main() {
  late FakeClock clock;

  setUp(() => clock = FakeClock(testNow));

  DailyStatsRepository repositoryOver(MockSharedPreferencesAsync prefs) =>
      DailyStatsRepository(prefs: prefs, clock: clock);

  test('counts no rounds today on a fresh install', () async {
    final repository = repositoryOver(memoryPrefs());

    expect(await repository.loadRoundsToday(), 0);
  });

  test('each recorded focus round adds one to today', () async {
    final repository = repositoryOver(memoryPrefs());

    expect(await repository.recordFocusRound(), 1);
    expect(await repository.recordFocusRound(), 2);
    expect(await repository.loadRoundsToday(), 2);
  });

  test("today's rounds survive a restart", () async {
    final prefs = memoryPrefs();
    await repositoryOver(prefs).recordFocusRound();
    await repositoryOver(prefs).recordFocusRound();

    expect(await repositoryOver(prefs).loadRoundsToday(), 2);
  });

  test('the count starts again from 0 after local midnight', () async {
    final repository = repositoryOver(memoryPrefs());
    clock.setTo(DateTime(2026, 12, 12, 23, 59));
    await repository.recordFocusRound();
    await repository.recordFocusRound();

    clock.setTo(DateTime(2026, 12, 13, 0, 1));

    expect(await repository.loadRoundsToday(), 0);
    expect(await repository.recordFocusRound(), 1);
  });

  test('rounds stored for another day read as 0', () async {
    final prefs = memoryPrefs({
      DailyStatsRepository.storageKey: '{"date":"2026-12-11","rounds":6}',
    });

    expect(await repositoryOver(prefs).loadRoundsToday(), 0);
  });

  test('reads rounds stored for today', () async {
    final prefs = memoryPrefs({
      DailyStatsRepository.storageKey: '{"date":"2026-12-12","rounds":3}',
    });

    expect(await repositoryOver(prefs).loadRoundsToday(), 3);
  });

  test('reads corrupt storage as no rounds', () async {
    final prefs = memoryPrefs({DailyStatsRepository.storageKey: '{not json'});

    expect(await repositoryOver(prefs).loadRoundsToday(), 0);
  });

  test('reads failing storage as no rounds', () async {
    final prefs = MockSharedPreferencesAsync();
    when(() => prefs.getString(any())).thenThrow(PlatformException(code: 'io'));

    expect(await repositoryOver(prefs).loadRoundsToday(), 0);
  });
}
