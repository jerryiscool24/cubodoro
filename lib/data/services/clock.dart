/// The only source of the current time in the app.
///
/// Everything that needs "now" takes a [Clock] by constructor, so tests can
/// swap in a fake clock and control time exactly.
abstract interface class Clock {
  /// The current local date and time.
  DateTime now();
}

/// The real [Clock], backed by the device's wall clock.
///
/// This is the one place in `lib/` allowed to read the system time.
final class SystemClock implements Clock {
  /// Creates a clock that reads the device's wall clock.
  const new();

  @override
  DateTime now() => DateTime.now();
}
