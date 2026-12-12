import 'dart:async';

import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/daily_goal.dart';
import 'package:cubodoro/domain/models/day_count.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:flutter/foundation.dart';

/// Today's focus rounds against the daily goal. Owned by `CubeViewModel`,
/// which hands it each session that ends.
///
/// The rounds are counted from the session log in the [SessionRepository]
/// and the goal lives in the [SettingsRepository]; both start loading when
/// this is created.
class DailyProgress extends ChangeNotifier {
  /// Creates the progress and starts loading it.
  new({
    required this._sessionRepository,
    required this._settingsRepository,
    required this._clock,
  }) {
    unawaited(reload());
  }

  final SessionRepository _sessionRepository;
  final SettingsRepository _settingsRepository;
  final Clock _clock;

  /// Focus rounds completed, as last read or recorded.
  late DayCount _rounds = DayCount(day: _clock.now(), count: 0);
  int _goal = DailyGoal.standard;
  bool _disposed = false;

  /// Focus rounds completed today: 0 until any are, and again from local
  /// midnight.
  int get roundsToday => _rounds.countOn(_clock.now());

  /// How many focus rounds the user aims for each day.
  int get goal => _goal;

  /// Adds [record] of a session that ended to the log, then counts today's
  /// rounds from it again.
  Future<void> record(SessionRecord record) async {
    await _sessionRepository.record(record);
    _setRounds(await _sessionRepository.completedFocusRoundsToday());
  }

  /// Sets the goal; it applies at once and is stored. Throws an
  /// [ArgumentError] for a goal outside [DailyGoal.min] to [DailyGoal.max],
  /// changing nothing.
  Future<void> setGoal(int goal) {
    // Throws for a goal out of range before anything changes.
    final saving = _settingsRepository.saveDailyGoal(goal);
    _goal = goal;
    notifyListeners();
    return saving;
  }

  /// Loads the stored values again, as after a backup replaced them.
  Future<void> reload() async {
    final goal = await _settingsRepository.loadDailyGoal();
    final rounds = await _sessionRepository.completedFocusRoundsToday();
    if (_disposed) return;
    _goal = goal;
    _setRounds(rounds);
  }

  void _setRounds(int rounds) {
    if (_disposed) return;
    _rounds = DayCount(day: _clock.now(), count: rounds);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
