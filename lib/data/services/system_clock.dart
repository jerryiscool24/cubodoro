import 'package:cubodoro/data/services/clock.dart';

/// The real [Clock], backed by the device's wall clock.
///
/// This is the one place in `lib/` allowed to read the system time.
final class SystemClock implements Clock {
  /// Creates a clock that reads the device's wall clock.
  const new();

  @override
  DateTime now() => DateTime.now();
}
