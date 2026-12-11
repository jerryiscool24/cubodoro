import 'package:cubodoro/data/services/clock.dart';

/// A [Clock] for tests: time stands still until the test sets or advances it.
final class FakeClock implements Clock {
  /// Creates a clock frozen at [initial].
  new(DateTime initial) : _now = initial;

  DateTime _now;

  @override
  DateTime now() => _now;

  /// Jumps the clock to [time].
  // A setter would clash with `now()`; `set` reads well in cascades.
  // ignore: use_setters_to_change_properties
  void set(DateTime time) => _now = time;

  /// Moves the clock forward (or back, if negative) by [duration].
  void advance(Duration duration) => _now = _now.add(duration);
}
