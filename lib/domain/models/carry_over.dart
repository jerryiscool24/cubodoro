import 'dart:math';

import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:meta/meta.dart';

/// An open task from an earlier day's plan, offered to today's: one tap
/// adds it, estimated at what is left of it.
///
/// Tasks stay on offer for [offerDays] days; older open tasks expire.
@immutable
final class CarryOver {
  /// Offers [task], open in the plan of [from] (`YYYY-MM-DD`), on which
  /// [roundsDone] focus rounds were completed.
  const new({required this.from, required this.task, required this.roundsDone});

  /// How many days back an open task is still offered.
  static const int offerDays = 7;

  /// The date (`YYYY-MM-DD`) of the plan the task is open in.
  final String from;

  /// The open task, as stored in its plan.
  final Task task;

  /// The completed focus rounds logged against [task].
  final int roundsDone;

  /// The Pomodoros left of [task]: its estimate less [roundsDone], never
  /// below [Task.minEstimate].
  int get estimate => max(Task.minEstimate, task.estimate - roundsDone);

  /// The task to add to today's plan at [order]: open, with the same
  /// title, the [estimate] left, carried from [from].
  Task taskAt(int order) => Task(
    order: order,
    title: task.title,
    estimate: estimate,
    carriedFrom: from,
  );

  /// The oldest date (`YYYY-MM-DD`) whose open tasks are still offered on
  /// [now]'s local day: [offerDays] calendar days before it.
  static String oldestDayOffered(DateTime now) =>
      localDateKey(DateTime(now.year, now.month, now.day - offerDays));

  @override
  bool operator ==(Object other) =>
      other is CarryOver &&
      other.from == from &&
      other.task == task &&
      other.roundsDone == roundsDone;

  @override
  int get hashCode => Object.hash(from, task, roundsDone);

  @override
  String toString() => 'CarryOver($task from $from, $roundsDone done)';
}
