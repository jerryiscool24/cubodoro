/// How a timed session ended, as kept in the session log.
///
/// Only [completed] focus sessions count as rounds.
enum SessionOutcome {
  /// The session ran to the end.
  completed,

  /// The user stopped the session before the end.
  stopped,

  /// The user skipped the session (for example a break).
  skipped,

  /// The user escaped the session's Focus lock with the system's unpin
  /// gesture. The session may have run on, but it is no round.
  interrupted,
}
