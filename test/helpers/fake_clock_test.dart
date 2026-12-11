import 'package:flutter_test/flutter_test.dart';

import 'fake_clock.dart';

void main() {
  group('FakeClock', () {
    test('returns the time it was created with', () {
      final clock = FakeClock(DateTime(2026, 12, 12, 9));

      expect(clock.now(), DateTime(2026, 12, 12, 9));
    });

    test('can be set to a new time', () {
      final clock = FakeClock(DateTime(2026, 12, 12, 9))
        ..set(DateTime(2027, 1, 1, 0, 0, 30));

      expect(clock.now(), DateTime(2027, 1, 1, 0, 0, 30));
    });

    test('advances by a duration, across midnight', () {
      final clock = FakeClock(DateTime(2026, 12, 12, 23, 50))
        ..advance(const Duration(minutes: 25));

      expect(clock.now(), DateTime(2026, 12, 13, 0, 15));
    });
  });
}
