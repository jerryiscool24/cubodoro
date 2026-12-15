import Foundation

/// When the running lock ends, where the app and both its extensions can
/// read it.
struct FocusLockEnd {
  /// The app group of the app and its extensions, as in their entitlements.
  static let appGroup = "group.dev.cubodoro.cubodoro"

  private static let key = "focusLockEndsAt"

  /// How much early the monitor may be called and still mean this end.
  private static let tolerance: TimeInterval = 2

  private let defaults: UserDefaults?

  init(defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) {
    self.defaults = defaults
  }

  /// The end; nil when nothing is locked.
  var date: Date? { defaults?.object(forKey: Self.key) as? Date }

  func save(_ date: Date?) { defaults?.set(date, forKey: Self.key) }

  /// Whether there is nothing to lock for any more at `now`.
  func isOver(at now: Date) -> Bool {
    guard let date else { return true }
    return now >= date.addingTimeInterval(-Self.tolerance)
  }
}
