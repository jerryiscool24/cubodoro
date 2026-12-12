import 'dart:async';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/task_save_result.dart';
import 'package:cubodoro/data/services/clock.dart';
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

  /// Removes [task] from its plan; the tasks after it move up one place.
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
