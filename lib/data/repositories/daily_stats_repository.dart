import 'dart:convert';

import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/day_count.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The single source of truth for how many focus rounds were completed
/// today.
///
/// The count is stored as JSON under one key together with the local date
/// it belongs to. A count stored for any other day than today, by the
/// [Clock], reads as 0, so the count starts again at local midnight.
class DailyStatsRepository {
  /// Creates the repository over the given key-value storage, reading
  /// "today" from [_clock].
  const new({required this._prefs, required this._clock});

  /// The storage key holding today's date and count as a JSON object.
  static const storageKey = 'dailyStats';

  final SharedPreferencesAsync _prefs;
  final Clock _clock;

  /// The focus rounds completed today.
  ///
  /// Unreadable or corrupt storage reads as 0 rather than failing the cube.
  Future<int> loadRoundsToday() async =>
      (await _loadStored()).countOn(_clock.now());

  /// Counts one more completed focus round today and returns today's new
  /// count.
  Future<int> recordFocusRound() async {
    final rounds = (await _loadStored()).addOne(_clock.now());
    await _prefs.setString(
      storageKey,
      jsonEncode({'date': _dateKey(rounds.day), 'rounds': rounds.count}),
    );
    return rounds.count;
  }

  /// The stored count with the day it belongs to; none (0 today) if there
  /// is none or it cannot be read.
  Future<DayCount> _loadStored() async {
    final none = DayCount(day: _clock.now(), count: 0);
    try {
      final stored = await _prefs.getString(storageKey);
      if (stored == null) return none;
      return switch (jsonDecode(stored)) {
        {'date': final String date, 'rounds': final int rounds} => DayCount(
          day: DateTime.parse(date),
          count: rounds,
        ),
        _ => none,
      };
    } on Object catch (error) {
      // Corrupt JSON or a platform failure must never break the cube.
      debugPrint('DailyStatsRepository: reading no rounds ($error)');
      return none;
    }
  }

  /// [time]'s local calendar date as `yyyy-mm-dd`.
  static String _dateKey(DateTime time) {
    String pad(int n, int width) => n.toString().padLeft(width, '0');
    return '${pad(time.year, 4)}-${pad(time.month, 2)}-${pad(time.day, 2)}';
  }
}
