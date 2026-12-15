import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

/// A day's plan: whether finishing a task finishes the plan.
void main() {
  const write = Task(id: 1, order: 1, title: 'Write', estimate: 2);
  const review = Task(id: 2, order: 2, title: 'Review', estimate: 3);
  const email = Task(id: 3, order: 3, title: 'Email', estimate: 1);

  DayPlan plan(List<Task> tasks) => DayPlan(date: '2026-12-12', tasks: tasks);

  group('isLastOpen', () {
    test('is true for the only open task', () {
      final day = plan([
        write.copyWith(status: TaskStatus.done),
        review,
        email.copyWith(status: TaskStatus.done),
      ]);

      expect(day.isLastOpen(review), isTrue);
    });

    test('is false while another task is still open', () {
      final day = plan([
        write,
        review,
        email.copyWith(status: TaskStatus.done),
      ]);

      expect(day.isLastOpen(write), isFalse);
      expect(day.isLastOpen(review), isFalse);
    });

    test('is true of a lone task', () {
      expect(plan([write]).isLastOpen(write), isTrue);
    });
  });
}
