import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/plan_session.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:meta/meta.dart';

/// Today's progress against today's plan, worked out from the plan and the
/// session log. Pure: it reads nothing and stores nothing.
@immutable
final class PlanProgress {
  /// The progress at [now] of [plan] given the session [records]; with no
  /// plan for [now]'s local day, the goal is [fixedGoal].
  const new({
    required this.plan,
    required this.records,
    required this.fixedGoal,
    required this.now,
  });

  /// The plan, as last read.
  final DayPlan plan;

  /// The session records to count from.
  final List<SessionRecord> records;

  /// The daily goal from settings, used when nothing is planned.
  final int fixedGoal;

  /// The moment the progress is read at; its local day is "today".
  final DateTime now;

  /// Whether [plan] is today's and has tasks. An empty plan, or one from a
  /// day local midnight has ended, counts as nothing planned.
  bool get isPlanned => plan.tasks.isNotEmpty && plan.date == localDateKey(now);

  /// How many focus rounds the user aims for today: the sum of the plan's
  /// estimates, or [fixedGoal] with nothing planned.
  int get goal => isPlanned
      ? plan.tasks.fold(0, (sum, task) => sum + task.estimate)
      : fixedGoal;

  /// Pomodoros done today: the completed focus rounds that ended on
  /// [now]'s local day, planned or not.
  int get done {
    final today = localDateKey(now);
    return _rounds
        .where((record) => localDateKey(record.endedAt.toLocal()) == today)
        .length;
  }

  /// The task focus sessions count toward: the first open task of today's
  /// plan by order; null with nothing planned or every task finished.
  Task? get currentTask {
    if (!isPlanned) return null;
    final open = plan.tasks.where((task) => task.status == TaskStatus.open);
    if (open.isEmpty) return null;
    return open.reduce(
      (first, task) => task.order < first.order ? task : first,
    );
  }

  /// The tasks to store, with new orders, to switch off the [currentTask]:
  /// the open tasks move round one place in the order, so the next open
  /// task after the current one comes first (and so is current), and the
  /// current one goes last. Done and other closed tasks keep their places.
  ///
  /// Empty with fewer than two open tasks: there is nothing to switch to.
  List<Task> get switchedTasks {
    if (!isPlanned) return const [];
    final open = [
      for (final task in plan.tasks)
        if (task.status == TaskStatus.open) task,
    ]..sort((a, b) => a.order.compareTo(b.order));
    if (open.length < 2) return const [];
    final rotated = [...open.skip(1), open.first];
    return [
      for (var i = 0; i < open.length; i++)
        rotated[i].copyWith(order: open[i].order),
    ];
  }

  /// Which session of the [currentTask] the next focus round is: the
  /// rounds done on it plus one, of its estimate. Null with no current
  /// task. The number can pass the estimate when a task takes longer than
  /// planned.
  PlanSession? get session {
    final task = currentTask;
    if (task == null) return null;
    return PlanSession(number: roundsDoneOn(task) + 1, of: task.estimate);
  }

  /// The completed focus rounds in [records] logged against [task], on any
  /// day.
  int roundsDoneOn(Task task) =>
      _rounds.where((record) => record.taskId == task.id).length;

  /// The completed focus rounds in [records].
  Iterable<SessionRecord> get _rounds => records.where(
    (record) =>
        record.kind == FaceKind.focus &&
        record.outcome == SessionOutcome.completed,
  );
}
