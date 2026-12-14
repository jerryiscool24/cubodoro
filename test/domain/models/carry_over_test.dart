import 'package:cubodoro/domain/models/carry_over.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

/// An open task from an earlier day, offered for today (#52).
void main() {
  const write = Task(id: 7, order: 2, title: 'Write', estimate: 3);

  CarryOver offer({int roundsDone = 0}) =>
      CarryOver(from: '2026-12-11', task: write, roundsDone: roundsDone);

  group('estimate', () {
    test('is the original estimate less the rounds already done', () {
      expect(offer(roundsDone: 1).estimate, 2);
    });

    test('is never below one Pomodoro', () {
      expect(offer(roundsDone: 5).estimate, 1);
    });
  });

  test("as today's task, keeps the title and names the day it came from", () {
    expect(
      offer(roundsDone: 1).taskAt(1),
      const Task(
        order: 1,
        title: 'Write',
        estimate: 2,
        carriedFrom: '2026-12-11',
      ),
    );
  });

  group('oldest day offered', () {
    test('is seven days before today', () {
      expect(
        CarryOver.oldestDayOffered(DateTime(2026, 12, 12, 9)),
        '2026-12-05',
      );
    });

    test('counts calendar days across a month end', () {
      expect(
        CarryOver.oldestDayOffered(DateTime(2026, 3, 3, 0, 30)),
        '2026-02-24',
      );
    });
  });
}
