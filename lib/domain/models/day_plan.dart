import 'package:cubodoro/domain/models/task.dart';
import 'package:meta/meta.dart';

/// The local calendar date of [time] as `YYYY-MM-DD`: how plans and
/// once-a-day flags name a day.
String localDateKey(DateTime time) =>
    '${time.year.toString().padLeft(4, '0')}-'
    '${time.month.toString().padLeft(2, '0')}-'
    '${time.day.toString().padLeft(2, '0')}';

/// What the user means to get done on one local day: up to
/// [Task.maxOrder] tasks, in order.
@immutable
final class DayPlan {
  /// Creates the plan of [date] (`YYYY-MM-DD`, see [localDateKey]) with
  /// [tasks] in order.
  const new({required this.date, required this.tasks});

  /// Creates the plan of [date] with nothing planned.
  const new empty(this.date) : tasks = const [];

  /// The local calendar date, `YYYY-MM-DD`.
  final String date;

  /// The plan's tasks, by order; empty when nothing is planned.
  final List<Task> tasks;

  /// Whether the plan already holds as many tasks as it can.
  bool get isFull => tasks.length >= Task.maxOrder;

  /// Whether no task but [task] is still open, so marking [task] done
  /// finishes the plan.
  bool isLastOpen(Task task) => !tasks.any(
    (other) => other.id != task.id && other.status == TaskStatus.open,
  );

  @override
  bool operator ==(Object other) =>
      other is DayPlan &&
      other.date == date &&
      other.tasks.length == tasks.length &&
      [for (var i = 0; i < tasks.length; i++) other.tasks[i] == tasks[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(date, Object.hashAll(tasks));

  @override
  String toString() => 'DayPlan($date, $tasks)';
}
