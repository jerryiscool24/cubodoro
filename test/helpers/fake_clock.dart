import 'package:cubodoro/data/services/clock.dart';

/// The default "now" for tests: 9 am on 12 December 2026, local time.
///
/// Use it wherever the exact time does not matter, so tests share one
/// reference point.
final testNow = DateTime(2026, 12, 12, 9);

/// A [Clock] for tests: time stands still until the test sets or advances it.
final class FakeClock implements Clock {
  /// Creates a clock frozen at [initial].
  new(DateTime initial) : _now = initial;

  DateTime _now;

  @override
  DateTime now() => _now;

  /// Jumps the clock to [time] and returns it.
  DateTime setTo(DateTime time) => _now = time;

  /// Moves the clock forward (or back, if negative) by [duration].
  void advance(Duration duration) => _now = _now.add(duration);
}
