import 'dart:async';

import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter/foundation.dart';

/// Builds the view model of a freshly opened intention screen.
typedef CreateIntention = IntentionViewModel Function();

/// The state of Today's intention: today's plan, read when the screen
/// opens, and every edit to it, stored at once.
///
/// Today is the local day the [Clock] reads when the view model is made.
class IntentionViewModel extends ChangeNotifier {
  /// Creates the view model and starts reading today's plan.
  new({
    required PlanRepository planRepository,
    required this._taskRepository,
    required Clock clock,
  }) : _day = clock.now() {
    unawaited(_load(planRepository));
  }

  final TaskRepository _taskRepository;
  final DateTime _day;

  List<Task> _tasks = const [];
  bool _disposed = false;

  /// Today's tasks, in order.
  List<Task> get tasks => _tasks;

  Future<void> _load(PlanRepository plans) async {
    final plan = await plans.planOn(_day);
    if (_disposed) return;
    _tasks = plan.tasks;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
