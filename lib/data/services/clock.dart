/// The only source of the current time in the app.
///
/// Everything that needs "now" takes a [Clock] by constructor, so tests can
/// swap in a fake clock and control time exactly. The real implementation is
/// `SystemClock`.
abstract interface class Clock {
  /// The current local date and time.
  DateTime now();
}
