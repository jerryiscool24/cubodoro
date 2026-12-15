/// What to do about a change, as `LockRules` decides it.
enum LockEffect {
  /// Log the session as escaped: the user left its lock with the system's
  /// unpin gesture.
  logEscape,

  /// Pause the session.
  pause,

  /// Resume the session.
  resume,

  /// Have the face in front land as if there were no lock: any session
  /// stops, and the face arms.
  landFront,
}
