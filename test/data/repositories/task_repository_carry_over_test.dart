import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/models/carry_over.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/helpers.dart';

/// Carry-over (#52): open tasks from up to seven days back are offered to
/// today's plan at what is left of their estimate; older ones expire.
void main() {
  late DatabaseService database;
  late FakeClock clock;
  late PlanRepository plans;
  late TaskRepository tasks;

  setUp(() {
    database = DatabaseService.inMemory();
    clock = FakeClock(testNow);
    plans = PlanRepository(database: database);
    tasks = TaskRepository(database: database, clock: clock);
  });

  tearDown(() async {
    await tasks.dispose();
    await database.close();
  });

  DateTime daysAgo(int days) =>
      DateTime(testNow.year, testNow.month, testNow.day - days, 9);

  /// Plans a task titled [title], estimated at [estimate], [days] days
  /// before today.
  Future<Task> planned(String title, {int days = 1, int estimate = 1}) async =>
      ((await tasks.addTask(
        daysAgo(days),
        title: title,
        estimate: estimate,
      )) as TaskSaved).task;

  /// Logs a focus session on [task] [days] days ago.
  Future<void> focusedOn(
    Task task, {
    int days = 1,
    SessionOutcome outcome = SessionOutcome.completed,
  }) {
    final ended = daysAgo(days);
    return database.addSessionRecord(
      SessionRecord(
        slot: FaceSlot.first,
        kind: FaceKind.focus,
        startedAt: ended.subtract(const Duration(minutes: 25)),
        endedAt: ended,
        planned: const Duration(minutes: 25),
        outcome: outcome,
        taskId: task.id,
      ),
    );
  }

  Future<List<String>> offeredTitles() async => [
    for (final offer in await tasks.carryOverOffers()) offer.task.title,
  ];

  test('open tasks from earlier days are offered, oldest first', () async {
    await planned('Yesterday');
    await planned('Last week', days: 7);
    final done = await planned('Finished', days: 2);
    await tasks.saveTask(done.copyWith(status: TaskStatus.done));
    await tasks.addTask(testNow, title: 'Today');

    expect(await offeredTitles(), ['Last week', 'Yesterday']);
  });

  test('an offer counts the completed focus rounds on its task', () async {
    final write = await planned('Write', estimate: 3);
    await focusedOn(write);
    await focusedOn(write, outcome: SessionOutcome.stopped);

    final offer = (await tasks.carryOverOffers()).single;

    expect(offer, CarryOver(from: '2026-12-11', task: write, roundsDone: 1));
    expect(offer.estimate, 2);
  });

  test('open tasks older than seven days expire and are not offered', () async {
    final old = await planned('Old', days: 8);
    await planned('Last week', days: 7);

    expect(await offeredTitles(), ['Last week']);
    expect(
      (await plans.planOn(daysAgo(8))).tasks.single,
      old.copyWith(status: TaskStatus.expired),
    );
  });

  test(
    'a task ignored for more than seven days expires as the days pass',
    () async {
      await planned('Ignored');

      // Planned on 11 December: seven days old on the 18th.
      clock.advance(const Duration(days: 6));
      expect(await offeredTitles(), ['Ignored']);

      clock.advance(const Duration(days: 1));
      expect(await offeredTitles(), isEmpty);
      expect(
        (await plans.planOn(daysAgo(1))).tasks.single.status,
        TaskStatus.expired,
      );
    },
  );

  test('carrying a task over adds it to today at what is left of it and '
      'marks the original carried', () async {
    final write = await planned('Write', estimate: 3);
    await focusedOn(write);
    await focusedOn(write);
    await tasks.addTask(testNow, title: 'Call the bank');
    final offer = (await tasks.carryOverOffers()).single;

    final result = await tasks.carryOver(offer, testNow);

    final today = (await plans.planOn(testNow)).tasks;
    expect(result, isA<TaskSaved>().having((r) => r.task, 'task', today[1]));
    expect(
      today[1],
      isA<Task>()
          .having((t) => t.order, 'order', 2)
          .having((t) => t.title, 'title', 'Write')
          .having((t) => t.estimate, 'estimate', 1)
          .having((t) => t.status, 'status', TaskStatus.open)
          .having((t) => t.carriedFrom, 'carriedFrom', '2026-12-11'),
    );
    expect(
      (await plans.planOn(daysAgo(1))).tasks.single,
      write.copyWith(status: TaskStatus.carried),
    );
    expect(await tasks.carryOverOffers(), isEmpty);
  });

  test('removing a carried task from today offers it again', () async {
    final write = await planned('Write', estimate: 2);
    final offer = (await tasks.carryOverOffers()).single;
    final copy = ((await tasks.carryOver(offer, testNow)) as TaskSaved).task;

    expect(await tasks.removeTask(copy), isTrue);

    expect((await plans.planOn(testNow)).tasks, isEmpty);
    expect((await plans.planOn(daysAgo(1))).tasks.single, write);
    expect(await offeredTitles(), ['Write']);
  });

  test('a carried task is announced', () async {
    await planned('Write');
    final offer = (await tasks.carryOverOffers()).single;
    var changes = 0;
    final subscription = tasks.changed.listen((_) => changes++);
    addTearDown(subscription.cancel);

    await tasks.carryOver(offer, testNow);
    await pumpEventQueue();

    expect(changes, 1);
  });

  test('a fourth task cannot be carried over and nothing changes', () async {
    await planned('Write');
    for (final title in ['One', 'Two', 'Three']) {
      await tasks.addTask(testNow, title: title);
    }
    final offer = (await tasks.carryOverOffers()).single;

    expect(
      await tasks.carryOver(offer, testNow),
      isA<TaskRejected>().having((r) => r.problems, 'problems', {
        TaskProblem.order,
      }),
    );
    expect(await offeredTitles(), ['Write']);
  });

  test('a failing database offers nothing', () async {
    await database.close();

    expect(await tasks.carryOverOffers(), isEmpty);
  });
}
