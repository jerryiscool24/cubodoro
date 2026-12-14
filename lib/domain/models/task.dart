import 'package:meta/meta.dart';

/// Where a [Task] stands.
enum TaskStatus {
  /// Still to do.
  open,

  /// Finished.
  done,

  /// Unfinished and carried over to a later day's plan.
  carried,

  /// Unfinished and no longer offered for carry-over.
  expired,
}

/// Why a [Task] cannot be saved: each value names the field that is out of
/// bounds.
enum TaskProblem {
  /// The order is outside 1 to `Task.maxOrder`.
  order,

  /// The title is blank or longer than `Task.maxTitleLength` characters.
  title,

  /// The estimate is outside `Task.minEstimate` to `Task.maxEstimate`.
  estimate,
}

/// One thing the user means to get done on a day: a line of a `DayPlan`.
@immutable
final class Task {
  /// Creates a task; [id] is null until it is stored.
  const new({
    required this.order,
    required this.title,
    required this.estimate,
    this.id,
    this.status = TaskStatus.open,
    this.carriedFrom,
  });

  /// The most tasks a plan holds, and so the highest [order].
  static const int maxOrder = 3;

  /// The most characters a title can have, so it fits on the cube.
  static const int maxTitleLength = 40;

  /// The fewest focus rounds a task can be estimated at.
  static const int minEstimate = 1;

  /// The most focus rounds a task can be estimated at.
  static const int maxEstimate = 4;

  /// The stored task's id; null before it is stored.
  final int? id;

  /// The task's place in its plan, 1 to [maxOrder].
  final int order;

  /// What the task is.
  final String title;

  /// How many focus rounds (Pomodoros) the task should take.
  final int estimate;

  /// Where the task stands.
  final TaskStatus status;

  /// The date (`YYYY-MM-DD`) of the plan this task was carried over from,
  /// if any.
  final String? carriedFrom;

  /// What stops this task being saved; empty when it is valid.
  Set<TaskProblem> get problems => {
    if (order < 1 || order > maxOrder) TaskProblem.order,
    if (title.trim().isEmpty || title.runes.length > maxTitleLength)
      TaskProblem.title,
    if (estimate < minEstimate || estimate > maxEstimate) TaskProblem.estimate,
  };

  /// A copy of this task with the given fields replaced.
  Task copyWith({
    int? id,
    int? order,
    String? title,
    int? estimate,
    TaskStatus? status,
    String? carriedFrom,
  }) => Task(
    id: id ?? this.id,
    order: order ?? this.order,
    title: title ?? this.title,
    estimate: estimate ?? this.estimate,
    status: status ?? this.status,
    carriedFrom: carriedFrom ?? this.carriedFrom,
  );

  @override
  bool operator ==(Object other) =>
      other is Task &&
      other.id == id &&
      other.order == order &&
      other.title == title &&
      other.estimate == estimate &&
      other.status == status &&
      other.carriedFrom == carriedFrom;

  @override
  int get hashCode =>
      Object.hash(id, order, title, estimate, status, carriedFrom);

  @override
  String toString() =>
      'Task(#$id, $order. "$title", $estimate, ${status.name}'
      '${carriedFrom == null ? '' : ', from $carriedFrom'})';
}
