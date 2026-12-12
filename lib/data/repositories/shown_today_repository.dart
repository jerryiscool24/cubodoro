import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which [DailyScreen]s were shown today, in the preferences.
///
/// Each screen keeps the local date (from the [Clock]) it was last shown
/// on, under [keyFor]; it was shown today if that is today's date. One key
/// per screen, so nothing piles up day after day.
class ShownTodayRepository {
  /// Creates the repository over the device's [_prefs], reading today from
  /// [_clock].
  const new({required this._prefs, required this._clock});

  final SharedPreferencesAsync _prefs;
  final Clock _clock;

  /// The preference key holding the date [screen] was last shown on.
  static String keyFor(DailyScreen screen) => 'shownOn.${screen.name}';

  /// Whether [screen] was shown on today's local date.
  ///
  /// Unreadable preferences read as not shown: showing a screen twice is
  /// better than never.
  Future<bool> isShownToday(DailyScreen screen) async {
    try {
      return await _prefs.getString(keyFor(screen)) == _today;
    } on Object catch (error) {
      debugPrint('ShownTodayRepository: reading ${screen.name} ($error)');
      return false;
    }
  }

  /// Records that [screen] was shown today. A failure to store it is
  /// logged, not thrown.
  Future<void> markShownToday(DailyScreen screen) async {
    try {
      await _prefs.setString(keyFor(screen), _today);
    } on Object catch (error) {
      debugPrint('ShownTodayRepository: storing ${screen.name} ($error)');
    }
  }

  String get _today => localDateKey(_clock.now());
}
