import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/day_recap.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

/// The day recap (#58): tasks done of planned, Pomodoros completed and
/// focus minutes, all from one day's plan and session log.
void main() {
  /// 6 pm on 12 December 2026, local time.
  final day = DateTime(2026, 12, 12, 18);
  const today = '2026-12-12';

  /// A session that ended at [endedAt], planned for [planned]: a completed
  /// focus round unless [outcome] or [kind] say otherwise.
  SessionRecord session(
    DateTime endedAt, {
    Duration planned = const Duration(minutes: 25),
    SessionOutcome outcome = SessionOutcome.completed,
    FaceKind kind = FaceKind.focus,
  }) => SessionRecord(
    slot: FaceSlot.first,
    kind: kind,
    startedAt: endedAt.subtract(planned),
    endedAt: endedAt,
    planned: planned,
    outcome: outcome,
  );

  DayRecap recap({
    List<Task> tasks = const [],
    String date = today,
    List<SessionRecord> records = const [],
  }) => DayRecap.of(
    plan: DayPlan(date: date, tasks: tasks),
    records: records,
    day: day,
  );

  final morning = DateTime(2026, 12, 12, 9);

  test('counts completed focus sessions and their planned minutes', () {
    final result = recap(
      records: [
        session(morning),
        session(morning.add(const Duration(hours: 1))),
      ],
    );

    expect((result.pomodoros, result.focusMinutes), (2, 50));
  });

  test('leaves stopped and skipped sessions out', () {
    final result = recap(
      records: [
        session(morning),
        session(morning, outcome: SessionOutcome.stopped),
        session(morning, outcome: SessionOutcome.skipped),
        session(morning, outcome: SessionOutcome.interrupted),
      ],
    );

    expect((result.pomodoros, result.focusMinutes), (1, 25));
  });

  test("counts the day's interrupted sessions as escapes, and only those", () {
    final result = recap(
      records: [
        session(morning),
        session(morning, outcome: SessionOutcome.stopped),
        session(morning, outcome: SessionOutcome.interrupted),
        session(morning, outcome: SessionOutcome.interrupted),
        session(
          DateTime(2026, 12, 11, 23, 59),
          outcome: SessionOutcome.interrupted,
        ),
      ],
    );

    expect(result.escapes, 2);
    expect(result, isNot(result.copyWith(escapes: 0)));
  });

  test('leaves breaks out', () {
    final result = recap(
      records: [
        session(morning),
        session(
          morning,
          kind: FaceKind.breakTime,
          planned: const Duration(minutes: 5),
        ),
      ],
    );

    expect((result.pomodoros, result.focusMinutes), (1, 25));
  });

  test('counts rounds migrated from Phase 1 with no minutes', () {
    final result = recap(
      records: [
        session(morning, planned: Duration.zero),
        session(morning, planned: Duration.zero),
        session(morning),
      ],
    );

    expect((result.pomodoros, result.focusMinutes), (3, 25));
  });

  test('counts each session on the local date it ended', () {
    final result = recap(
      records: [
        // Started before midnight, ended after: today's.
        session(DateTime(2026, 12, 12, 0, 10)),
        // Ended just before midnight: yesterday's.
        session(DateTime(2026, 12, 11, 23, 59)),
        // Tomorrow's.
        session(DateTime(2026, 12, 13, 0, 1)),
      ],
    );

    expect((result.pomodoros, result.focusMinutes), (1, 25));
  });

  test('with no plan, shows no tasks but still counts the rest', () {
    final result = recap(records: [session(morning)]);

    expect(result.isPlanned, isFalse);
    expect(
      result,
      const DayRecap(
        tasksDone: 0,
        tasksPlanned: 0,
        pomodoros: 1,
        focusMinutes: 25,
      ),
    );
  });

  group('tasks', () {
    const write = Task(id: 1, order: 1, title: 'Write', estimate: 2);
    const review = Task(id: 2, order: 2, title: 'Review', estimate: 1);
    const email = Task(id: 3, order: 3, title: 'Email', estimate: 1);

    test('counts the done tasks of the planned ones', () {
      final result = recap(
        tasks: [
          write.copyWith(status: TaskStatus.done),
          review,
          email,
        ],
      );

      expect((result.tasksDone, result.tasksPlanned), (1, 3));
    });

    test('with every task done, counts them all', () {
      final result = recap(
        tasks: [
          for (final task in [write, review, email])
            task.copyWith(status: TaskStatus.done),
        ],
      );

      expect((result.tasksDone, result.tasksPlanned), (3, 3));
    });

    test('a plan of another day counts as nothing planned', () {
      final result = recap(
        date: '2026-12-11',
        tasks: [write.copyWith(status: TaskStatus.done)],
      );

      expect((result.tasksDone, result.tasksPlanned), (0, 0));
    });
  });

  test('copyWith changes only the figures given', () {
    const recap = DayRecap(
      tasksDone: 1,
      tasksPlanned: 3,
      pomodoros: 4,
      focusMinutes: 100,
    );

    expect(recap.copyWith(), recap);
    expect(
      recap.copyWith(tasksDone: 2, focusMinutes: 125),
      const DayRecap(
        tasksDone: 2,
        tasksPlanned: 3,
        pomodoros: 4,
        focusMinutes: 125,
      ),
    );
    expect(
      recap.copyWith(tasksPlanned: 0, pomodoros: 0),
      const DayRecap(
        tasksDone: 1,
        tasksPlanned: 0,
        pomodoros: 0,
        focusMinutes: 100,
      ),
    );
  });
}
