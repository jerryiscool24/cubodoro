import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const task = Task(order: 1, title: 'Write the report', estimate: 2);

  group('Task.problems', () {
    test('a titled task of order 1 to 3 and estimate 1 to 4 has none', () {
      for (final order in [1, 2, 3]) {
        for (final estimate in [1, 2, 3, 4]) {
          expect(
            task.copyWith(order: order, estimate: estimate).problems,
            isEmpty,
          );
        }
      }
    });

    test('an order outside 1 to 3 is a problem', () {
      expect(task.copyWith(order: 0).problems, {TaskProblem.order});
      expect(task.copyWith(order: 4).problems, {TaskProblem.order});
    });

    test('an estimate outside 1 to 4 is a problem', () {
      expect(task.copyWith(estimate: 0).problems, {TaskProblem.estimate});
      expect(task.copyWith(estimate: 5).problems, {TaskProblem.estimate});
    });

    test('a title of 40 characters is fine, 41 is a problem', () {
      expect(task.copyWith(title: 'a' * 40).problems, isEmpty);
      expect(task.copyWith(title: 'a' * 41).problems, {TaskProblem.title});
    });

    test('a blank title is a problem', () {
      expect(task.copyWith(title: '').problems, {TaskProblem.title});
      expect(task.copyWith(title: '   ').problems, {TaskProblem.title});
    });

    test('the title counts characters, not UTF-16 units', () {
      expect(task.copyWith(title: '🍅' * 40).problems, isEmpty);
    });
  });

  test('a new task is open, unsaved and not carried over', () {
    expect(task.status, TaskStatus.open);
    expect(task.carriedFrom, isNull);
    expect(task.id, isNull);
  });

  group('DayPlan', () {
    final tasks = [
      for (final order in [1, 2, 3]) task.copyWith(order: order),
    ];

    test('is full with three tasks', () {
      expect(
        DayPlan(date: '2026-12-12', tasks: tasks.sublist(0, 2)).isFull,
        isFalse,
      );
      expect(DayPlan(date: '2026-12-12', tasks: tasks).isFull, isTrue);
    });
  });

  group('localDateKey', () {
    test('is the local date as YYYY-MM-DD, whatever the time', () {
      expect(localDateKey(DateTime(2026, 3, 7, 23, 59)), '2026-03-07');
      expect(localDateKey(DateTime(2026, 12, 12)), '2026-12-12');
    });
  });
}
