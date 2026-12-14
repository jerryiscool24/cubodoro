/// How a check-in was answered. What each means is up to whoever asked.
enum CheckInAnswer {
  /// Keep the task current: Keep going after focus, Continue after a
  /// break. Also what no answer before the deadline, or a new session
  /// starting, counts as.
  stay,

  /// Move off the task: Done after focus, Switch task after a break.
  moveOn,
}
