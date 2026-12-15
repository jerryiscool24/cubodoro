import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:meta/meta.dart';

/// What one local day came to: tasks done of tasks planned, Pomodoros
/// completed, focus minutes and Focus lock escapes, all worked out from the
/// day's plan and the session log. Pure: it reads nothing and stores nothing.
@immutable
final class DayRecap {
  /// Creates a recap with the given figures.
  const new({
    required this.tasksDone,
    required this.tasksPlanned,
    required this.pomodoros,
    required this.focusMinutes,
    this.escapes = 0,
  });

  /// The recap of [day]'s local calendar date from its [plan] and the
  /// session [records].
  ///
  /// Only completed focus sessions count as Pomodoros, and interrupted ones
  /// as escapes, each on the local date it ended on. Focus minutes are the
  /// sum of the Pomodoros' planned durations, in whole minutes: rounds
  /// migrated from Phase 1 were planned for no time, so they add Pomodoros
  /// but no minutes. A [plan] of another day counts as nothing planned.
  factory of({
    required DayPlan plan,
    required List<SessionRecord> records,
    required DateTime day,
  }) {
    final date = localDateKey(day);
    Iterable<SessionRecord> focusThat(SessionOutcome outcome) => records.where(
      (record) =>
          record.kind == FaceKind.focus &&
          record.outcome == outcome &&
          localDateKey(record.endedAt.toLocal()) == date,
    );
    final rounds = focusThat(SessionOutcome.completed);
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
      escapes: focusThat(SessionOutcome.interrupted).length,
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

  /// How many times the user left a locked focus session that day.
  final int escapes;

  /// Whether anything was planned that day.
  bool get isPlanned => tasksPlanned > 0;

  /// This recap with the given figures changed.
  DayRecap copyWith({
    int? tasksDone,
    int? tasksPlanned,
    int? pomodoros,
    int? focusMinutes,
    int? escapes,
  }) => DayRecap(
    tasksDone: tasksDone ?? this.tasksDone,
    tasksPlanned: tasksPlanned ?? this.tasksPlanned,
    pomodoros: pomodoros ?? this.pomodoros,
    focusMinutes: focusMinutes ?? this.focusMinutes,
    escapes: escapes ?? this.escapes,
  );

  @override
  bool operator ==(Object other) =>
      other is DayRecap &&
      other.tasksDone == tasksDone &&
      other.tasksPlanned == tasksPlanned &&
      other.pomodoros == pomodoros &&
      other.focusMinutes == focusMinutes &&
      other.escapes == escapes;

  @override
  int get hashCode =>
      Object.hash(tasksDone, tasksPlanned, pomodoros, focusMinutes, escapes);

  @override
  String toString() =>
      'DayRecap($tasksDone of $tasksPlanned tasks, $pomodoros Pomodoros, '
      '$focusMinutes min, $escapes escapes)';
}
