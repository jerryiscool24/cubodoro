import 'package:cubodoro/domain/models/check_in.dart';
import 'package:cubodoro/domain/models/check_in_kind.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const task = Task(order: 1, title: 'Write the report', estimate: 2);
  final endedAt = DateTime.utc(2026, 3, 2, 9, 25);

  test('a check-in after a session waits 10 seconds from its end', () {
    final checkIn = CheckIn.after(
      endedAt,
      kind: CheckInKind.afterFocus,
      task: task,
    );

    expect(checkIn.deadline, DateTime.utc(2026, 3, 2, 9, 25, 10));
  });

  test('copies compare by value', () {
    final checkIn = CheckIn.after(
      endedAt,
      kind: CheckInKind.afterFocus,
      task: task,
    );

    expect(checkIn.copyWith(), checkIn);
    expect(checkIn.copyWith().hashCode, checkIn.hashCode);
    expect(checkIn.copyWith(kind: CheckInKind.afterBreak), isNot(checkIn));
  });
}
