import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:meta/meta.dart';

/// What one local day came to: tasks done of tasks planned, Pomodoros
/// completed and focus minutes, all worked out from the day's plan and the
/// session log. Pure: it reads nothing and stores nothing.
@immutable
final class DayRecap {
  /// Creates a recap with the given figures.
  const new({
    required this.tasksDone,
    required this.tasksPlanned,
    required this.pomodoros,
    required this.focusMinutes,
  });

  /// The recap of [day]'s local calendar date from its [plan] and the
  /// session [records].
  ///
  /// Only completed focus sessions count, each on the local date it ended
  /// on. Focus minutes are the sum of their planned durations, in whole
  /// minutes: rounds migrated from Phase 1 were planned for no time, so
  /// they add Pomodoros but no minutes. A [plan] of another day counts as
  /// nothing planned.
  factory of({
    required DayPlan plan,
    required List<SessionRecord> records,
    required DateTime day,
  }) {
    final date = localDateKey(day);
    final rounds = records.where(
      (record) =>
          record.kind == FaceKind.focus &&
          record.outcome == SessionOutcome.completed &&
          localDateKey(record.endedAt.toLocal()) == date,
    );
    final focused = rounds.fold(
      Duration.zero,
      (sum, record) => sum + record.planned,
    );
    final tasks = plan.date == date ? plan.tasks : const <Task>[];
    return DayRecap(
      tasksDone: tasks.where((task) => task.status == TaskStatus.done).length,
      tasksPlanned: tasks.length,
      pomodoros: rounds.length,
      focusMinutes: focused.inMinutes,
    );
  }

  /// The day's planned tasks marked done.
  final int tasksDone;

  /// How many tasks the day's plan holds; 0 with nothing planned.
  final int tasksPlanned;

  /// The focus sessions completed that day.
  final int pomodoros;

  /// The planned minutes of the focus sessions completed that day.
  final int focusMinutes;

  /// Whether anything was planned that day.
  bool get isPlanned => tasksPlanned > 0;

  /// This recap with the given figures changed.
  DayRecap copyWith({
    int? tasksDone,
    int? tasksPlanned,
    int? pomodoros,
    int? focusMinutes,
  }) => DayRecap(
    tasksDone: tasksDone ?? this.tasksDone,
    tasksPlanned: tasksPlanned ?? this.tasksPlanned,
    pomodoros: pomodoros ?? this.pomodoros,
    focusMinutes: focusMinutes ?? this.focusMinutes,
  );

  @override
  bool operator ==(Object other) =>
      other is DayRecap &&
      other.tasksDone == tasksDone &&
      other.tasksPlanned == tasksPlanned &&
      other.pomodoros == pomodoros &&
      other.focusMinutes == focusMinutes;

  @override
  int get hashCode =>
      Object.hash(tasksDone, tasksPlanned, pomodoros, focusMinutes);

  @override
  String toString() =>
      'DayRecap($tasksDone of $tasksPlanned tasks, $pomodoros Pomodoros, '
      '$focusMinutes min)';
}
