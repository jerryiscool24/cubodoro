import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The single source of truth for the app's settings.
///
/// Each setting is stored under its own key. Until the user changes one,
/// nothing is stored and its default is returned.
class SettingsRepository {
  /// Creates the repository over the given key-value storage.
  const new({required this._prefs});

  /// The storage key holding whether auto cycle is on.
  static const autoCycleKey = 'autoCycle';

  final SharedPreferencesAsync _prefs;

  /// Whether a finished focus session rolls the cube to a break face.
  ///
  /// On by default. Unreadable storage falls back to the default rather than
  /// failing the cube.
  Future<bool> loadAutoCycle() async {
    try {
      return await _prefs.getBool(autoCycleKey) ?? true;
    } on Object catch (error) {
      debugPrint('SettingsRepository: falling back to auto cycle on ($error)');
      return true;
    }
  }

  /// Stores whether auto cycle is on.
  Future<void> saveAutoCycle(bool on) => _prefs.setBool(autoCycleKey, on);

  // Daily goal (#22): how many focus rounds the user aims for each day.

  /// The storage key holding the daily goal.
  static const dailyGoalKey = 'dailyGoal';

  /// The daily goal until the user sets one.
  static const defaultDailyGoal = 8;

  /// The smallest daily goal the user can set.
  static const minDailyGoal = 1;

  /// The largest daily goal the user can set: two full rows of dots.
  static const maxDailyGoal = 16;

  /// How many focus rounds the user aims for each day.
  ///
  /// [defaultDailyGoal] until set. A stored goal outside [minDailyGoal] to
  /// [maxDailyGoal], or unreadable storage, falls back to the default.
  Future<int> loadDailyGoal() async {
    try {
      final goal = await _prefs.getInt(dailyGoalKey);
      if (goal == null || goal < minDailyGoal || goal > maxDailyGoal) {
        return defaultDailyGoal;
      }
      return goal;
    } on Object catch (error) {
      debugPrint(
        'SettingsRepository: falling back to the default goal ($error)',
      );
      return defaultDailyGoal;
    }
  }

  /// Stores the daily goal.
  ///
  /// Throws an [ArgumentError] for a [goal] outside [minDailyGoal] to
  /// [maxDailyGoal], storing nothing.
  Future<void> saveDailyGoal(int goal) {
    RangeError.checkValueInInterval(goal, minDailyGoal, maxDailyGoal, 'goal');
    return _prefs.setInt(dailyGoalKey, goal);
  }
}
