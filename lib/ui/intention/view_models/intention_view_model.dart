import 'dart:async';

import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/carry_over.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter/foundation.dart';

/// Builds the view model of a freshly opened intention screen.
typedef CreateIntention = IntentionViewModel Function();

/// The state of Today's intention: today's plan and the open tasks from
/// earlier days offered to it, read when the screen opens, and every edit
/// to it, stored at once.
///
/// Today is the local day the [Clock] reads when the view model is made.
/// Edits take a task as shown and apply to its latest state, found by its
/// id.
class IntentionViewModel extends ChangeNotifier {
  /// Creates the view model and starts reading today's plan.
  new({
    required this._planRepository,
    required this._taskRepository,
    required Clock clock,
  }) : _day = clock.now() {
    unawaited(_reload());
  }

  final PlanRepository _planRepository;
  final TaskRepository _taskRepository;
  final DateTime _day;

  List<Task> _tasks = const [];
  List<CarryOver> _offers = const [];
  bool _disposed = false;

  /// Today's tasks, in order.
  List<Task> get tasks => _tasks;

  /// Whether another task fits in today's plan.
  bool get canAdd => _tasks.length < Task.maxOrder;

  /// The open tasks from earlier days that can be carried over to today,
  /// oldest first; none once today's plan is full.
  List<CarryOver> get offers => canAdd ? _offers : const [];

  /// Adds the task of [offer] to today's plan at what is left of its
  /// estimate, and stops offering it.
  Future<void> carryOver(CarryOver offer) async {
    final result = await _taskRepository.carryOver(offer, _day);
    if (result case TaskSaved(:final task)) {
      _offers = List.unmodifiable(_offers.where((other) => other != offer));
      _update([..._tasks, task]);
    }
  }

  /// Adds a task titled [title], estimated at one Pomodoro, after today's
  /// tasks. A title that is blank or too long, or a fourth task, is not
  /// added.
  Future<void> add(String title) async {
    final result = await _taskRepository.addTask(_day, title: title.trim());
    if (result case TaskSaved(:final task)) _update([..._tasks, task]);
  }

  /// Renames [shown] to [title]. A blank or too long title is not
  /// stored, and the task keeps its stored title.
  Future<void> rename(Task shown, String title) =>
      _save(shown, (task) => task.copyWith(title: title.trim()));

  /// Sets the estimate of [shown] to [estimate] Pomodoros, 1 to 4.
  Future<void> setEstimate(Task shown, int estimate) =>
      _save(shown, (task) => task.copyWith(estimate: estimate));

  /// Removes [shown] from today's plan. A task carried over from an
  /// earlier day is offered again.
  Future<void> remove(Task shown) async {
    final task = _latest(shown);
    if (task == null) return;
    if (await _taskRepository.removeTask(task)) await _reload();
  }

  Future<void> _save(Task shown, Task Function(Task task) change) async {
    final task = _latest(shown);
    if (task == null) return;
    final result = await _taskRepository.saveTask(change(task));
    if (result case TaskSaved(task: final saved)) {
      _update([
        for (final other in _tasks)
          if (other.id == saved.id) saved else other,
      ]);
    }
  }

  /// The latest state of [shown] in today's plan; none once it is gone.
  Task? _latest(Task shown) {
    for (final task in _tasks) {
      if (task.id == shown.id) return task;
    }
    return null;
  }

  Future<void> _reload() async {
    final plan = await _planRepository.planOn(_day);
    _offers = List.unmodifiable(await _taskRepository.carryOverOffers());
    _update(plan.tasks);
  }

  void _update(List<Task> tasks) {
    if (_disposed) return;
    _tasks = List.unmodifiable(tasks);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
