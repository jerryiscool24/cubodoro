import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/domain/models/daily_goal.dart';
import 'package:flutter/foundation.dart';

/// The single source of truth for the app's settings.
///
/// Each setting is stored under its own key. Until the user changes one,
/// nothing is stored and its default is returned.
class SettingsRepository {
  /// Creates the repository over the app's [_database].
  const new({required this._database});

  /// The setting key holding whether auto cycle is on.
  static const autoCycleKey = 'autoCycle';

  final DatabaseService _database;

  /// Whether a finished focus session rolls the cube to a break face.
  ///
  /// On by default. An unreadable database falls back to the default rather
  /// than failing the cube.
  Future<bool> loadAutoCycle() async {
    try {
      return await _database.setting(autoCycleKey) != 'false';
    } on Object catch (error) {
      debugPrint('SettingsRepository: falling back to auto cycle on ($error)');
      return true;
    }
  }

  /// Stores whether auto cycle is on.
  Future<void> saveAutoCycle(bool on) =>
      _database.putSetting(autoCycleKey, '$on');

  // Daily goal (#22): how many focus rounds the user aims for each day.

  /// The setting key holding the daily goal.
  static const dailyGoalKey = 'dailyGoal';

  /// How many focus rounds the user aims for each day.
  ///
  /// [DailyGoal.standard] until set. A stored goal outside [DailyGoal.min]
  /// to [DailyGoal.max], or an unreadable database, falls back to it.
  Future<int> loadDailyGoal() async {
    try {
      final goal = int.tryParse(await _database.setting(dailyGoalKey) ?? '');
      return goal != null && DailyGoal.allows(goal) ? goal : DailyGoal.standard;
    } on Object catch (error) {
      debugPrint(
        'SettingsRepository: falling back to the default goal ($error)',
      );
      return DailyGoal.standard;
    }
  }

  /// Stores the daily goal.
  ///
  /// Throws an [ArgumentError] for a [goal] outside [DailyGoal.min] to
  /// [DailyGoal.max], storing nothing. It throws at once, before returning
  /// a future, so a caller can rely on it to refuse a goal before acting
  /// on it.
  Future<void> saveDailyGoal(int goal) {
    // Not async: the range error must reach the caller synchronously.
    RangeError.checkValueInInterval(goal, DailyGoal.min, DailyGoal.max, 'goal');
    return _database.putSetting(dailyGoalKey, '$goal');
  }
}
