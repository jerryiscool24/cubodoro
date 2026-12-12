import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/helpers.dart';

/// Today's plan, read through [PlanRepository] and changed through
/// [TaskRepository], over the in-memory database.
void main() {
  late DatabaseService database;
  late PlanRepository plans;
  late TaskRepository tasks;
  final today = testNow;
  final tomorrow = testNow.add(const Duration(days: 1));

  setUp(() {
    database = DatabaseService.inMemory();
    plans = PlanRepository(database: database);
    tasks = TaskRepository(database: database, clock: FakeClock(testNow));
  });

  tearDown(() async {
    await tasks.dispose();
    await database.close();
  });

  /// The titles of the plan of [day], in order.
  Future<List<String>> titlesOn(DateTime day) async => [
    for (final task in (await plans.planOn(day)).tasks) task.title,
  ];

  Task saved(TaskSaveResult result) => (result as TaskSaved).task;

  test('a day with nothing planned has an empty plan', () async {
    expect(
      await plans.planOn(today),
      const DayPlan(date: '2026-12-12', tasks: []),
    );
  });

  test('added tasks are kept in order, open, estimated at 1', () async {
    await tasks.addTask(today, title: 'Write the report');
    await tasks.addTask(today, title: 'Call the bank');

    final plan = await plans.planOn(DateTime(2026, 12, 12, 23));
    expect(plan.date, '2026-12-12');
    expect(
      [for (final task in plan.tasks) (task.order, task.title, task.estimate)],
      [(1, 'Write the report', 1), (2, 'Call the bank', 1)],
    );
    expect(
      plan.tasks.map((task) => task.status),
      everyElement(TaskStatus.open),
    );
    expect(plan.tasks.map((task) => task.id), everyElement(isNotNull));
  });

  test('a plan belongs to its local day', () async {
    await tasks.addTask(today, title: 'Today');
    await tasks.addTask(tomorrow, title: 'Tomorrow');

    expect(await titlesOn(today), ['Today']);
    expect(await titlesOn(tomorrow), ['Tomorrow']);
  });

  test('a fourth task is rejected and nothing is stored', () async {
    for (final title in ['One', 'Two', 'Three']) {
      await tasks.addTask(today, title: title);
    }

    final result = await tasks.addTask(today, title: 'Four');

    expect(
      result,
      isA<TaskRejected>().having((r) => r.problems, 'problems', {
        TaskProblem.order,
      }),
    );
    expect(await titlesOn(today), ['One', 'Two', 'Three']);
  });

  test('a title over 40 characters or blank is rejected', () async {
    expect(await tasks.addTask(today, title: 'a' * 41), isA<TaskRejected>());
    expect(await tasks.addTask(today, title: ' '), isA<TaskRejected>());
    expect(await titlesOn(today), isEmpty);
  });

  test('an edited title and estimate are kept', () async {
    final task = saved(await tasks.addTask(today, title: 'Draft'));

    final result = await tasks.saveTask(
      task.copyWith(title: 'Final draft', estimate: 4),
    );

    expect(result, isA<TaskSaved>());
    expect((await plans.planOn(today)).tasks, [
      task.copyWith(title: 'Final draft', estimate: 4),
    ]);
  });

  test('an estimate outside 1 to 4 is rejected and not stored', () async {
    final task = saved(await tasks.addTask(today, title: 'Draft'));

    expect(
      await tasks.saveTask(task.copyWith(estimate: 5)),
      isA<TaskRejected>().having((r) => r.problems, 'problems', {
        TaskProblem.estimate,
      }),
    );
    expect((await plans.planOn(today)).tasks.single.estimate, 1);
  });

  test('a status change is kept', () async {
    final task = saved(await tasks.addTask(today, title: 'Draft'));

    await tasks.saveTask(task.copyWith(status: TaskStatus.done));

    expect((await plans.planOn(today)).tasks.single.status, TaskStatus.done);
  });

  test('removing a task closes the gap in the order', () async {
    final first = saved(await tasks.addTask(today, title: 'One'));
    await tasks.addTask(today, title: 'Two');
    await tasks.addTask(today, title: 'Three');

    await tasks.removeTask(first);

    final plan = await plans.planOn(today);
    expect(
      [for (final task in plan.tasks) (task.order, task.title)],
      [(1, 'Two'), (2, 'Three')],
    );
    await tasks.addTask(today, title: 'Four');
    expect(await titlesOn(today), ['Two', 'Three', 'Four']);
  });

  test('every change is announced', () async {
    var changes = 0;
    final subscription = tasks.changed.listen((_) => changes++);
    addTearDown(subscription.cancel);

    final task = saved(await tasks.addTask(today, title: 'One'));
    await tasks.saveTask(task.copyWith(estimate: 2));
    await tasks.removeTask(task);
    await tasks.addTask(today, title: '');
    await pumpEventQueue();

    expect(changes, 3);
  });

  test('a failing database reads as an empty plan', () async {
    await database.close();

    expect(
      await plans.planOn(today),
      const DayPlan(date: '2026-12-12', tasks: []),
    );
    expect(await tasks.addTask(today, title: 'One'), isA<TaskSaveFailed>());
  });
}
