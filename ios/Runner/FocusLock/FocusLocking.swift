import Foundation

/// Blocks other apps for the Focus lock channel: `ScreenTimeLock`, or a fake
/// in tests.
@MainActor
protocol FocusLocking: AnyObject {
  /// Called when the user has taken the permission back.
  var onPermissionRevoked: (() -> Void)? { get set }

  /// Asks the user for the permission; whether they gave it.
  func requestPermission() async -> Bool

  /// Blocks other apps until `end`, replacing any lock in place. If it
  /// throws, nothing is blocked.
  func lock(until end: Date) throws

  /// Lifts the lock, if any.
  func unlock()

  /// Lets the apps in `selection` through every later lock.
  func allowApps(_ selection: String?) throws

  /// Opens the app picker on `selection`; nil if the user cancelled.
  func pickAllowedApps(from selection: String?) async throws -> PickedApps?
}

/// What the user picked: the apps, encoded, and how many they are.
struct PickedApps {
  let selection: String
  let count: Int
}
