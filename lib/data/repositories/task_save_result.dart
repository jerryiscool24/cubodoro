import 'package:cubodoro/domain/models/task.dart';

/// What saving a [Task] came to.
sealed class TaskSaveResult {
  const new();
}

/// The task was stored.
final class TaskSaved extends TaskSaveResult {
  /// Creates the result for a stored [task].
  const new(this.task);

  /// The task as stored, with its id.
  final Task task;
}

/// The task was not stored because of its [problems].
final class TaskRejected extends TaskSaveResult {
  /// Creates the result for a task with [problems].
  const new(this.problems);

  /// What is wrong with the task; never empty.
  final Set<TaskProblem> problems;
}

/// The task was valid but storage failed with [error].
final class TaskSaveFailed extends TaskSaveResult {
  /// Creates the result for a storage failure.
  const new(this.error);

  /// What storage raised.
  final Object error;
}
