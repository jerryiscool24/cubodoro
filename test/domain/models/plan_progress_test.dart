import 'package:cubodoro/domain/models/carry_over.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/plan_progress.dart';
import 'package:cubodoro/domain/models/plan_session.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

/// Today's progress against the plan (#51): the goal follows the plan's
/// estimates, the fixed goal stands in without one, and the current task is
/// the first open one.
void main() {
  /// 9 am on 12 December 2026, local time.
  final now = DateTime(2026, 12, 12, 9);
  const today = '2026-12-12';

  const write = Task(id: 1, order: 1, title: 'Write', estimate: 2);
  const review = Task(id: 2, order: 2, title: 'Review', estimate: 3);

  /// A session on [taskId] that ended at [endedAt]: a completed focus round
  /// unless [outcome] or [kind] say otherwise.
  SessionRecord session(
    DateTime endedAt, {
    int? taskId,
    SessionOutcome outcome = SessionOutcome.completed,
    FaceKind kind = FaceKind.focus,
  }) => SessionRecord(
    slot: FaceSlot.first,
    kind: kind,
    startedAt: endedAt.subtract(const Duration(minutes: 25)),
    endedAt: endedAt,
    planned: const Duration(minutes: 25),
    outcome: outcome,
    taskId: taskId,
  );

  PlanProgress progress({
    List<Task> tasks = const [],
    String date = today,
    List<SessionRecord> records = const [],
    int fixedGoal = 8,
    DateTime? at,
  }) => PlanProgress(
    plan: DayPlan(date: date, tasks: tasks),
    records: records,
    fixedGoal: fixedGoal,
    now: at ?? now,
  );

  group('goal', () {
    test('with no plan, is the fixed goal', () {
      expect(progress(fixedGoal: 6).goal, 6);
    });

    test('with a plan, is the sum of its estimates', () {
      expect(progress(tasks: [write, review], fixedGoal: 6).goal, 5);
    });

    test("is the fixed goal again once local midnight ends the plan's day", () {
      expect(
        progress(tasks: [write, review], date: '2026-12-11', fixedGoal: 6).goal,
        6,
      );
    });

    test('follows an estimate changed mid-day, keeping the rounds done', () {
      final records = [session(now.subtract(const Duration(hours: 1)))];
      final before = progress(tasks: [write, review], records: records);
      final after = progress(
        tasks: [write, review.copyWith(estimate: 4)],
        records: records,
      );

      expect((before.goal, before.done), (5, 1));
      expect((after.goal, after.done), (6, 1));
    });
  });

  group('done', () {
    test('counts completed focus rounds, not stopped ones or breaks', () {
      final p = progress(
        records: [
          session(now.subtract(const Duration(hours: 2))),
          session(
            now.subtract(const Duration(hours: 1)),
            outcome: SessionOutcome.stopped,
          ),
          session(
            now.subtract(const Duration(minutes: 30)),
            kind: FaceKind.breakTime,
          ),
        ],
      );

      expect(p.done, 1);
    });

    test('starts again at local midnight', () {
      final p = progress(
        records: [
          session(DateTime(2026, 12, 11, 23, 50)),
          session(DateTime(2026, 12, 12, 0, 10)),
        ],
        at: DateTime(2026, 12, 12, 0, 15),
      );

      expect(p.done, 1);
    });
  });

  group('current task', () {
    test('is none with no plan, and so is session N of M', () {
      final p = progress();

      expect(p.currentTask, isNull);
      expect(p.session, isNull);
    });

    test('is none once local midnight ends the plan', () {
      expect(
        progress(tasks: [write, review], date: '2026-12-11').currentTask,
        isNull,
      );
    });

    test('is the first open task by order', () {
      expect(progress(tasks: [write, review]).currentTask, write);
    });

    test('advances as tasks are done', () {
      final tasks = [write.copyWith(status: TaskStatus.done), review];

      expect(progress(tasks: tasks).currentTask, review);
    });

    test('is none once every task is done, the goal staying the plan', () {
      final p = progress(
        tasks: [
          write.copyWith(status: TaskStatus.done),
          review.copyWith(status: TaskStatus.done),
        ],
      );

      expect(p.currentTask, isNull);
      expect(p.session, isNull);
      expect(p.goal, 5);
    });

    test('is on session N of M: its completed rounds plus one, of its '
        'estimate', () {
      final ended = now.subtract(const Duration(hours: 1));
      final tasks = [write.copyWith(status: TaskStatus.done), review];

      expect(
        progress(tasks: tasks).session,
        const PlanSession(number: 1, of: 3),
      );
      expect(
        progress(
          tasks: tasks,
          records: [
            session(ended, taskId: 1),
            session(ended, taskId: 2),
            session(ended, taskId: 2, outcome: SessionOutcome.stopped),
          ],
        ).session,
        const PlanSession(number: 2, of: 3),
      );
    });
  });

  group('carry-over', () {
    final yesterday = now.subtract(const Duration(days: 1));

    /// [write] as left open yesterday, after [rounds] focus rounds on it.
    ({CarryOver offer, List<SessionRecord> records}) leftOpen(int rounds) {
      final records = [
        for (var i = 0; i < rounds; i++) session(yesterday, taskId: write.id),
      ];
      final yesterdays = PlanProgress(
        plan: const DayPlan(date: '2026-12-11', tasks: [write]),
        records: records,
        fixedGoal: 8,
        now: yesterday,
      );
      return (
        offer: CarryOver(
          from: '2026-12-11',
          task: write,
          roundsDone: yesterdays.roundsDoneOn(write),
        ),
        records: records,
      );
    }

    test("adds what is left of the task's estimate to today's goal", () {
      final (:offer, :records) = leftOpen(1);
      final carried = offer.taskAt(1).copyWith(id: 9);

      final p = progress(tasks: [carried, review], records: records);

      expect(p.goal, 1 + 3);
      expect(p.done, 0);
    });

    test('starts the carried task again at session 1', () {
      final (:offer, :records) = leftOpen(1);
      final carried = offer.taskAt(1).copyWith(id: 9);

      expect(
        progress(tasks: [carried], records: records).session,
        const PlanSession(number: 1, of: 1),
      );
    });

    test('carries at least one Pomodoro when the estimate was used up', () {
      final (:offer, :records) = leftOpen(3);

      expect(
        progress(
          tasks: [offer.taskAt(1).copyWith(id: 9)],
          records: records,
        ).goal,
        1,
      );
    });
  });
}
