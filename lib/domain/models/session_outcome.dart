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

  /// Something outside the user's control ended the session early, such as
  /// the system ending Focus lock. Not in the PRD's list: added with the
  /// first schema so Focus lock needs no schema change.
  interrupted,
}
