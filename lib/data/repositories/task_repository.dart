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
  }) => _addAfterPlanned(
    day,
    (order) => Task(order: order, title: title, estimate: estimate),
    (date, task) => _database.tasks.add(date, task, createdAt: _clock.now()),
  );

  /// Stores [task], a task read from a plan, in place of the stored one:
  /// its title, estimate, status and order.
  ///
  /// Rejected and failed as [addTask] is.
  Future<TaskSaveResult> saveTask(Task task) => _store(() async {
    final problems = task.problems;
    if (problems.isNotEmpty) return TaskRejected(problems);
    await _database.tasks.update(task);
    return TaskSaved(task);
  });

  /// Stores each of [tasks], tasks read from one plan, as [saveTask] does,
  /// all of them or none, announced once on [changed]: so a plan read
  /// meanwhile never sees half of a reorder.
  ///
  /// The first task with a problem rejects them all ([TaskRejected]) and
  /// nothing is stored; a storage failure is returned as [TaskSaveFailed].
  /// The result of storing them all is the last task saved.
  Future<TaskSaveResult> saveTasks(List<Task> tasks) => _store(() async {
    for (final task in tasks) {
      final problems = task.problems;
      if (problems.isNotEmpty) return TaskRejected(problems);
    }
    await _database.tasks.updateAll(tasks);
    return TaskSaved(tasks.last);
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
      await _database.tasks.expireOpenBefore(oldest);
      final open = await _database.tasks.openBetween(oldest, localDateKey(now));
      final rounds = await _database.tasks.completedFocusRounds([
        for (final (:task, date: _) in open) ?task.id,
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
      _addAfterPlanned(
        day,
        offer.taskAt,
        (date, task) => _database.tasks.addCarried(
          date,
          task,
          originalId: _storedId(offer.task),
          createdAt: _clock.now(),
        ),
      );

  /// Removes [task] from its plan; the tasks after it move up one place.
  /// A task carried over from an earlier day puts its original back to
  /// open, so it is offered again.
  ///
  /// Whether it was removed: a storage failure returns false.
  Future<bool> removeTask(Task task) async {
    try {
      await _database.tasks.remove(_storedId(task));
      _changed.add(null);
      return true;
    } on Object catch (error) {
      debugPrint('TaskRepository: could not remove $task ($error)');
      return false;
    }
  }

  /// Makes the task to add with [taskAt], at the order after the tasks
  /// already planned on the local day of [day], and stores it with [add],
  /// unless it has a problem.
  Future<TaskSaveResult> _addAfterPlanned(
    DateTime day,
    Task Function(int order) taskAt,
    Future<Task> Function(String date, Task task) add,
  ) => _store(() async {
    final date = localDateKey(day);
    final planned = await _database.tasks.on(date);
    final task = taskAt(planned.length + 1);
    final problems = task.problems;
    if (problems.isNotEmpty) return TaskRejected(problems);
    return TaskSaved(await add(date, task));
  });

  /// The id of [task], read from a plan; an [ArgumentError] for a task
  /// never stored, which the caller reports as a failure.
  static int _storedId(Task task) =>
      task.id ?? (throw ArgumentError.value(task, 'task', 'Not stored'));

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
