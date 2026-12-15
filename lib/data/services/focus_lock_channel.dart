/// The Focus lock platform-channel contract: every name and payload key
/// that crosses it, declared here once.
///
/// The Kotlin and Swift sides mirror these values, each with a contract
/// test; `test/data/services/channel_focus_lock_test.dart` is the Dart one.
/// Change one only together with all three. A call that fails answers with
/// a platform error.
abstract final class FocusLockChannel {
  /// The method channel the app calls the platform on.
  static const String methods = 'cubodoro/focus_lock';

  /// The event channel the platform tells the app on: each event is
  /// [unpinned] or [permissionRevoked], a string.
  static const String events = 'cubodoro/focus_lock/events';

  /// Method, no payload: answers a bool, whether the device can lock.
  static const String isSupported = 'isSupported';

  /// Method, no payload: asks the user, then answers a bool, whether they
  /// gave the permission.
  static const String requestPermission = 'requestPermission';

  /// Method with the payload `{untilMillis: int}`: locks until
  /// [untilMillis], then answers null.
  static const String lock = 'lock';

  /// Method, no payload: lifts the lock, if any, then answers null.
  static const String unlock = 'unlock';

  /// Key of [lock]'s payload: when the lock ends, as an int of
  /// milliseconds since the Unix epoch (UTC).
  static const String untilMillis = 'untilMillis';

  /// Event: the user left with the system's unpin gesture.
  static const String unpinned = 'unpinned';

  /// Event: the user took the permission back.
  static const String permissionRevoked = 'permissionRevoked';

  // The allow list (iOS only, #64).

  /// Method with the payload `{selection: String?}`: opens the system's app
  /// picker on [selection], then answers `{selection: String, count: int}`,
  /// or null if the user cancelled.
  static const String pickAllowedApps = 'pickAllowedApps';

  /// Method with the payload `{selection: String?}`: lets the apps in
  /// [selection] through every later [lock], then answers null. A selection
  /// that can't be read is an error.
  static const String allowApps = 'allowApps';

  /// Key of the allow list's payloads: the picked apps as the platform
  /// encoded them, an opaque string, or null for none.
  static const String selection = 'selection';

  /// Key of [pickAllowedApps]'s answer: how many apps were picked, an int.
  static const String count = 'count';
}
