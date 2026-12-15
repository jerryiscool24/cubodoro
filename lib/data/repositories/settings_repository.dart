import 'dart:convert';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/database/device_settings.dart';
import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:cubodoro/domain/models/daily_goal.dart';
import 'package:cubodoro/domain/quotes/quote_schedule.dart';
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

  // Daily quote (#53): whether it shows, and which one is due.

  /// The setting key holding whether the daily quote shows.
  static const dailyQuoteKey = 'dailyQuote';

  /// The setting key holding the seed of the install's quote order.
  static const quoteSeedKey = 'quoteSeed';

  /// The setting key holding the local date of the last quote shown.
  static const lastQuoteDateKey = 'lastQuoteDate';

  /// The setting key holding the last quote's place in the quote order.
  static const quoteIndexKey = 'quoteIndex';

  /// Whether the daily quote shows on the first launch of each day.
  ///
  /// On by default. An unreadable database falls back to the default.
  Future<bool> loadDailyQuote() async {
    try {
      return await _database.setting(dailyQuoteKey) != 'false';
    } on Object catch (error) {
      debugPrint('SettingsRepository: falling back to daily quote on ($error)');
      return true;
    }
  }

  /// Stores whether the daily quote shows.
  Future<void> saveDailyQuote(bool on) =>
      _database.putSetting(dailyQuoteKey, '$on');

  // Focus lock (#62): whether other apps are blocked during focus.

  /// The setting key holding whether Focus lock is on.
  static const focusLockKey = 'focusLock';

  /// Whether other apps are blocked while a focus face runs.
  ///
  /// Off by default. An unreadable database falls back to the default, so
  /// nothing is ever blocked by mistake.
  Future<bool> loadFocusLock() async {
    try {
      return await _database.setting(focusLockKey) == 'true';
    } on Object catch (error) {
      debugPrint('SettingsRepository: falling back to Focus lock off ($error)');
      return false;
    }
  }

  /// Stores whether Focus lock is on.
  Future<void> saveFocusLock(bool on) =>
      _database.putSetting(focusLockKey, '$on');

  /// The setting key holding the apps Focus lock lets through (iOS). It
  /// stays on this device: a backup leaves it out.
  static const String allowListKey = allowListSettingKey;

  /// The apps the user lets through Focus lock; null if they never picked
  /// any, or if the list is unreadable, so they are asked again.
  Future<AllowList?> loadAllowList() async {
    try {
      final stored = await _database.setting(allowListKey);
      return switch (jsonDecode(stored ?? 'null')) {
        {'selection': final String selection, 'count': final int count} =>
          AllowList(selection: selection, count: count),
        _ => null,
      };
    } on Object catch (error) {
      debugPrint('SettingsRepository: falling back to no allow list ($error)');
      return null;
    }
  }

  /// Stores the apps Focus lock lets through, or that none were picked.
  Future<void> saveAllowList(AllowList? list) => _database.putSetting(
    allowListKey,
    jsonEncode(
      list == null ? null : {'selection': list.selection, 'count': list.count},
    ),
  );

  /// The install's quote schedule; null before the first quote, or if any
  /// part of it is missing or unreadable (a new schedule starts then).
  Future<QuoteSchedule?> loadQuoteSchedule() async {
    try {
      final seed = int.tryParse(await _database.setting(quoteSeedKey) ?? '');
      final index = int.tryParse(await _database.setting(quoteIndexKey) ?? '');
      final date = await _database.setting(lastQuoteDateKey);
      if (seed == null || index == null || date == null) return null;
      return QuoteSchedule(seed: seed, lastQuoteDate: date, quoteIndex: index);
    } on Object catch (error) {
      debugPrint('SettingsRepository: starting a new quote order ($error)');
      return null;
    }
  }

  /// Stores [schedule], once it has picked a quote.
  Future<void> saveQuoteSchedule(QuoteSchedule schedule) async {
    final date = schedule.lastQuoteDate;
    if (date == null) return;
    await _database.putSetting(quoteSeedKey, '${schedule.seed}');
    await _database.putSetting(lastQuoteDateKey, date);
    await _database.putSetting(quoteIndexKey, '${schedule.quoteIndex}');
  }
}
