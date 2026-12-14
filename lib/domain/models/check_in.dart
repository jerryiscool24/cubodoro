import 'package:cubodoro/domain/models/check_in_answer.dart';
import 'package:cubodoro/domain/models/check_in_kind.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:meta/meta.dart';

/// A question about the current [task], asked as a session ends, waiting
/// for an answer until [deadline].
@immutable
final class CheckIn {
  /// Creates a check-in of [kind] about [task].
  const new({required this.kind, required this.task, required this.deadline});

  /// The check-in of [kind] about [task] for a session that ended at
  /// [endedAt]: it waits [timeout] from then.
  factory after(
    DateTime endedAt, {
    required CheckInKind kind,
    required Task task,
  }) => CheckIn(kind: kind, task: task, deadline: endedAt.add(timeout));

  /// How long a check-in waits for an answer after its session ends.
  static const timeout = Duration(seconds: 10);

  /// When it is asked, and so what it asks.
  final CheckInKind kind;

  /// The task it asks about.
  final Task task;

  /// When no answer counts as [CheckInAnswer.stay].
  final DateTime deadline;

  /// A copy with the given fields replaced.
  CheckIn copyWith({CheckInKind? kind, Task? task, DateTime? deadline}) =>
      CheckIn(
        kind: kind ?? this.kind,
        task: task ?? this.task,
        deadline: deadline ?? this.deadline,
      );

  @override
  bool operator ==(Object other) =>
      other is CheckIn &&
      other.kind == kind &&
      other.task == task &&
      other.deadline == deadline;

  @override
  int get hashCode => Object.hash(kind, task, deadline);

  @override
  String toString() => 'CheckIn(${kind.name}, ${task.title}, by $deadline)';
}
