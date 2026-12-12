import 'package:cubodoro/domain/models/day_count.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final evening = DateTime(2026, 12, 12, 22);

  group('DayCount', () {
    test('reads its count on its own day, at any time of it', () {
      final count = DayCount(day: evening, count: 3);

      expect(count.countOn(DateTime(2026, 12, 12)), 3);
      expect(count.countOn(DateTime(2026, 12, 12, 23, 59)), 3);
    });

    test('reads 0 on any other day', () {
      final count = DayCount(day: evening, count: 3);

      expect(count.countOn(DateTime(2026, 12, 13, 0, 1)), 0);
      expect(count.countOn(DateTime(2026, 12, 11, 23)), 0);
    });

    test('adds one on the same day', () {
      final count = DayCount(day: evening, count: 3);

      final added = count.addOne(DateTime(2026, 12, 12, 23));

      expect(added.countOn(evening), 4);
    });

    test('adding on a later day starts again from 1', () {
      final count = DayCount(day: evening, count: 3);
      final tomorrow = DateTime(2026, 12, 13, 9);

      final added = count.addOne(tomorrow);

      expect(added.countOn(tomorrow), 1);
      expect(added.countOn(evening), 0);
    });

    test('equal counts on the same day are equal, whatever the time', () {
      expect(
        DayCount(day: evening, count: 3),
        DayCount(day: DateTime(2026, 12, 12, 8), count: 3),
      );
      expect(
        DayCount(day: evening, count: 3),
        isNot(DayCount(day: evening, count: 4)),
      );
    });
  });
}
