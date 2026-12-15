import FamilyControls
import Foundation
import Testing

@testable import Runner

/// The lock against the real Screen Time API, as far as it goes on a
/// simulator that was never given the permission.
@MainActor
struct ScreenTimeLockTests {
  @available(iOS 16.0, *)
  @Test(.enabled(if: AuthorizationCenter.shared.authorizationStatus == .notDetermined))
  func lockWithoutPermissionReportsItAndLeavesNothingBehind() {
    let lock = ScreenTimeLock()
    var revocations = 0
    lock.onPermissionRevoked = { revocations += 1 }
    #expect(revocations == 0)

    #expect(throws: (any Error).self) {
      // 5 minutes, less than the system takes without `MonitoringWindow`.
      try lock.lock(until: Date(timeIntervalSinceNow: 5 * 60))
    }

    #expect(revocations == 1)
    #expect(FocusLockEnd().date == nil)
  }

  @available(iOS 16.0, *)
  @Test func selectionSurvivesBeingStored() throws {
    let none = try FamilyActivitySelection(encoded: nil)
    let stored = try FamilyActivitySelection(encoded: none.encoded())
    #expect(stored == none)
    #expect(stored.includeEntireCategory)
  }

  @available(iOS 16.0, *)
  @Test(arguments: ["", "not base64!", "e30x"])
  func selectionThatCannotBeReadIsAnError(encoded: String) {
    #expect(throws: (any Error).self) {
      try FamilyActivitySelection(encoded: encoded)
    }
  }

  @available(iOS 16.0, *)
  @Test func storedEndReachesTheAppGroup() {
    let end = Date(timeIntervalSince1970: 1_797_071_460)
    FocusLockEnd().save(end)
    defer { FocusLockEnd().save(nil) }
    #expect(UserDefaults(suiteName: FocusLockEnd.appGroup) != nil)
    #expect(FocusLockEnd().date == end)
  }
}
