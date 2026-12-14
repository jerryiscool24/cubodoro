import 'dart:async';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/task_save_result.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/carry_over.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter/foundation.dart';

export 'task_save_result.dart';

/// The only writer of the tasks in the day plans: every change is stored
/// at once, and only valid tasks ([Task.problems] empty) are stored.
///
/// Each stored change is announced on [changed], so anything showing a
/// plan (read through `PlanRepository`) can follow it live.
class TaskRepository {
  /// Creates the repository over the app's [_database]; [_clock] stamps
  /// when a plan is made.
  new({required this._database, required this._clock});

  final DatabaseService _database;
  final Clock _clock;
  final _changed = StreamController<void>.broadcast();

  /// Fires after each task is stored or removed.
  Stream<void> get changed => _changed.stream;

  /// Adds a task titled [title], estimated at [estimate], after the
  /// tasks already planned on the local day of [day].
  ///
  /// A task that would be past [Task.maxOrder] or has another problem is
  /// rejected ([TaskRejected]) and nothing is stored. A storage failure is
  /// returned as [TaskSaveFailed], never thrown.
  Future<TaskSaveResult> addTask(
    DateTime day, {
    required String title,
    int estimate = Task.minEstimate,
  }) => _store(() async {
    final date = localDateKey(day);
    final planned = await _database.tasksOn(date);
    final task = Task(
      order: planned.length + 1,
      title: title,
      estimate: estimate,
    );
    final problems = task.problems;
    if (problems.isNotEmpty) return TaskRejected(problems);
    return TaskSaved(
      await _database.addTask(date, task, createdAt: _clock.now()),
    );
  });

  /// Stores [task], a task read from a plan, in place of the stored one:
  /// its title, estimate, status and order.
  ///
  /// Rejected and failed as [addTask] is.
  Future<TaskSaveResult> saveTask(Task task) => _store(() async {
    final problems = task.problems;
    if (problems.isNotEmpty) return TaskRejected(problems);
    await _database.updateTask(task);
    return TaskSaved(task);
  });

  /// The open tasks from the [CarryOver.offerDays] days before today, by
  /// the [Clock], offered to today's plan: oldest first, each with the
  /// focus rounds completed on it.
  ///
  /// Open tasks older than that are marked expired first, so they are
  /// never offered again. An unreadable database offers nothing.
  Future<List<CarryOver>> carryOverOffers() async {
    final now = _clock.now();
    try {
      final oldest = CarryOver.oldestDayOffered(now);
      await _database.expireOpenTasksBefore(oldest);
      final open = await _database.openTasksBetween(oldest, localDateKey(now));
      final rounds = await _database.completedFocusRoundsOn([
        for (final (:task, date: _) in open) task.id!,
      ]);
      return [
        for (final (:date, :task) in open)
          CarryOver(from: date, task: task, roundsDone: rounds[task.id] ?? 0),
      ];
    } on Object catch (error) {
      debugPrint('TaskRepository: offering no carry-over ($error)');
      return const [];
    }
  }

  /// Adds the task of [offer] after the tasks already planned on the local
  /// day of [day], at what is left of its estimate, and marks the original
  /// carried.
  ///
  /// Rejected and failed as [addTask] is; then nothing changes.
  Future<TaskSaveResult> carryOver(CarryOver offer, DateTime day) =>
      _store(() async {
        final date = localDateKey(day);
        final planned = await _database.tasksOn(date);
        final task = offer.taskAt(planned.length + 1);
        final problems = task.problems;
        if (problems.isNotEmpty) return TaskRejected(problems);
        return TaskSaved(
          await _database.addCarriedTask(
            date,
            task,
            originalId: offer.task.id!,
            createdAt: _clock.now(),
          ),
        );
      });

  /// Removes [task] from its plan; the tasks after it move up one place.
  /// A task carried over from an earlier day puts its original back to
  /// open, so it is offered again.
  ///
  /// Whether it was removed: a storage failure returns false.
  Future<bool> removeTask(Task task) async {
    try {
      await _database.removeTask(task.id!);
      _changed.add(null);
      return true;
    } on Object catch (error) {
      debugPrint('TaskRepository: could not remove $task ($error)');
      return false;
    }
  }

  Future<TaskSaveResult> _store(Future<TaskSaveResult> Function() save) async {
    try {
      final result = await save();
      if (result is TaskSaved) _changed.add(null);
      return result;
    } on Object catch (error) {
      debugPrint('TaskRepository: could not store a task ($error)');
      return TaskSaveFailed(error);
    }
  }

  /// Stops [changed].
  Future<void> dispose() => _changed.close();
}
