import 'dart:async';

import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_log_result.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/daily_goal.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/plan_progress.dart';
import 'package:cubodoro/domain/models/plan_session.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter/foundation.dart';

/// Today's focus rounds against the daily goal. Owned by `CubeViewModel`,
/// which hands it each session that ends.
///
/// Reads today's plan from the [PlanRepository], today's session log from
/// the [SessionRepository] and the fixed goal from the [SettingsRepository],
/// and works the rest out with [PlanProgress]. All start loading when this
/// is created; the plan is read again each time `planChanged` fires.
class DailyProgress extends ChangeNotifier {
  /// Creates the progress and starts loading it. With no plan repository
  /// nothing is ever planned.
  new({
    required this._sessionRepository,
    required this._settingsRepository,
    required this._clock,
    this._planRepository,
    Stream<void>? planChanged,
  }) {
    _planChanges = planChanged?.listen((_) => unawaited(_reloadPlan()));
    unawaited(reload());
  }

  final SessionRepository _sessionRepository;
  final SettingsRepository _settingsRepository;
  final PlanRepository? _planRepository;
  final Clock _clock;
  late final StreamSubscription<void>? _planChanges;

  late DayPlan _plan = DayPlan.empty(localDateKey(_clock.now()));
  List<SessionRecord> _records = const [];
  int _fixedGoal = DailyGoal.standard;
  bool _disposed = false;

  /// Today's progress, as last read, at the [Clock]'s now: once local
  /// midnight passes it reads as a new day with nothing done or planned.
  PlanProgress get progress => PlanProgress(
    plan: _plan,
    records: _records,
    fixedGoal: _fixedGoal,
    now: _clock.now(),
  );

  /// Focus rounds completed today ([PlanProgress.done]).
  int get roundsToday => progress.done;

  /// How many focus rounds the user aims for today ([PlanProgress.goal]).
  int get goal => progress.goal;

  /// The goal from settings, used when nothing is planned.
  int get fixedGoal => _fixedGoal;

  /// Whether [fixedGoal] can go a round lower: it is above [DailyGoal.min].
  bool get canLowerGoal => _fixedGoal > DailyGoal.min;

  /// Whether [fixedGoal] can go a round higher: it is below
  /// [DailyGoal.max].
  bool get canRaiseGoal => _fixedGoal < DailyGoal.max;

  /// The task focus rounds count toward ([PlanProgress.currentTask]).
  Task? get currentTask => progress.currentTask;

  /// Which session of the [currentTask] the next or running focus round
  /// is ([PlanProgress.session]).
  PlanSession? get session => progress.session;

  /// The tasks to store to switch off the [currentTask]
  /// ([PlanProgress.switchedTasks]).
  List<Task> get switchedTasks => progress.switchedTasks;

  /// Adds [record] of a session that ended to the log, then reads today's
  /// log again.
  Future<void> record(SessionRecord record) async {
    await _sessionRepository.record(record);
    final records = await _recordsToday();
    if (_disposed) return;
    _records = records;
    notifyListeners();
  }

  /// Sets the fixed goal; it applies at once and is stored. Throws an
  /// [ArgumentError] for a goal outside [DailyGoal.min] to [DailyGoal.max],
  /// changing nothing.
  Future<void> setGoal(int goal) {
    // Throws for a goal out of range before anything changes.
    final saving = _settingsRepository.saveDailyGoal(goal);
    _fixedGoal = goal;
    notifyListeners();
    return saving;
  }

  /// Loads the stored values again, as after a backup replaced them.
  Future<void> reload() async {
    final goal = await _settingsRepository.loadDailyGoal();
    final records = await _recordsToday();
    final plan = await _planToday();
    if (_disposed) return;
    _fixedGoal = goal;
    _records = records;
    _plan = plan;
    notifyListeners();
  }

  Future<void> _reloadPlan() async {
    final plan = await _planToday();
    if (_disposed) return;
    _plan = plan;
    notifyListeners();
  }

  Future<DayPlan> _planToday() async {
    final now = _clock.now();
    return await _planRepository?.planOn(now) ??
        DayPlan.empty(localDateKey(now));
  }

  /// Today's session log; an unreadable one reads as empty rather than
  /// failing the cube.
  Future<List<SessionRecord>> _recordsToday() async =>
      switch (await _sessionRepository.recordsOn(_clock.now())) {
        SessionLogRead(:final records) => records,
        SessionLogUnreadable() => const [],
      };

  @override
  void dispose() {
    _disposed = true;
    unawaited(_planChanges?.cancel());
    super.dispose();
  }
}
