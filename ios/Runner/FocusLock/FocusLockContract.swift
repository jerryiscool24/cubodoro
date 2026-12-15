/// The Focus lock platform-channel contract, mirrored from
/// `lib/data/services/focus_lock_channel.dart`, which says what each name
/// means. Change one only together with the other and both contract tests.
enum FocusLockContract {
  static let methods = "cubodoro/focus_lock"
  static let events = "cubodoro/focus_lock/events"

  static let isSupported = "isSupported"
  static let requestPermission = "requestPermission"
  static let lock = "lock"
  static let unlock = "unlock"
  static let pickAllowedApps = "pickAllowedApps"
  static let allowApps = "allowApps"

  static let untilMillis = "untilMillis"
  static let selection = "selection"
  static let count = "count"

  static let permissionRevoked = "permissionRevoked"
}
