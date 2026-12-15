import Flutter
import Foundation
import Testing

@testable import Runner

/// The Focus lock channel contract as literals, the same ones the Dart tests
/// check: `test/data/services/channel_focus_lock_test.dart` and
/// `ios_focus_lock_test.dart`.
@MainActor
struct FocusLockContractTests {
  private let lock = FakeLock()

  private func call(_ method: String, _ arguments: Any? = nil) async -> Any? {
    await call(method, arguments, on: FocusLockHandler(lock: lock))
  }

  private func call(
    _ method: String, _ arguments: Any?, on handler: FocusLockHandler
  ) async -> Any? {
    await withCheckedContinuation { continuation in
      handler.handle(FlutterMethodCall(methodName: method, arguments: arguments)) {
        continuation.resume(returning: $0)
      }
    }
  }

  @Test func channelsHaveTheSharedNames() {
    #expect(FocusLockContract.methods == "cubodoro/focus_lock")
    #expect(FocusLockContract.events == "cubodoro/focus_lock/events")
  }

  @Test func isSupportedOnlyWithALock() async {
    #expect(await call("isSupported") as? Bool == true)
    let unsupported = FocusLockHandler(lock: nil)
    #expect(await call("isSupported", nil, on: unsupported) as? Bool == false)
    #expect(await call("unlock", nil, on: unsupported) is FlutterError)
  }

  @Test(arguments: [true, false])
  func requestPermissionAnswersAsTheUserDid(grants: Bool) async {
    lock.grants = grants
    #expect(await call("requestPermission") as? Bool == grants)
  }

  @Test func lockReadsItsEndInMillisecondsSinceTheEpoch() async {
    #expect(await call("lock", ["untilMillis": 1_797_071_460_000]) == nil)
    // 2026-12-12 10:31 UTC.
    #expect(lock.lockedUntil == Date(timeIntervalSince1970: 1_797_071_460))
  }

  @Test func lockThatFailsOrHasNoEndIsAnError() async {
    #expect(await call("lock") is FlutterError)
    lock.fails = true
    #expect(await call("lock", ["untilMillis": 1_797_071_460_000]) is FlutterError)
  }

  @Test func unlockLiftsTheLock() async {
    _ = await call("lock", ["untilMillis": 1_797_071_460_000])
    #expect(await call("unlock") == nil)
    #expect(lock.lockedUntil == nil)
  }

  @Test func pickAllowedAppsAnswersTheSelectionAndItsCount() async throws {
    lock.picks = PickedApps(selection: "b64", count: 3)
    let answer = await call("pickAllowedApps", ["selection": "old"])
    let picked = try #require(answer as? [String: Any])
    #expect(picked["selection"] as? String == "b64")
    #expect(picked["count"] as? Int == 3)
    #expect(picked.count == 2)
    #expect(lock.pickedFrom == "old")
  }

  @Test func cancelledPickAnswersNull() async {
    #expect(await call("pickAllowedApps", ["selection": NSNull()]) == nil)
    #expect(lock.pickedFrom == nil)
  }

  @Test func allowAppsTakesASelectionOrNull() async {
    #expect(await call("allowApps", ["selection": "b64"]) == nil)
    #expect(lock.allowed == "b64")
    #expect(await call("allowApps", ["selection": NSNull()]) == nil)
    #expect(lock.allowed == nil)
  }

  @Test func unreadableSelectionIsAnError() async {
    lock.fails = true
    #expect(await call("allowApps", ["selection": "b64"]) is FlutterError)
    #expect(await call("pickAllowedApps", ["selection": "b64"]) is FlutterError)
  }

  @Test func revokedPermissionIsSentAsItHappens() {
    let handler = FocusLockHandler(lock: lock)
    var events: [String?] = []
    _ = handler.onListen(withArguments: nil) { events.append($0 as? String) }
    #expect(events.isEmpty)
    lock.onPermissionRevoked?()
    #expect(events == ["permissionRevoked"])
  }

  @Test func permissionRevokedBeforeListeningIsSentOnceOnListening() {
    let handler = FocusLockHandler(lock: lock)
    lock.onPermissionRevoked?()
    var events: [String?] = []
    _ = handler.onListen(withArguments: nil) { events.append($0 as? String) }
    _ = handler.onCancel(withArguments: nil)
    _ = handler.onListen(withArguments: nil) { events.append($0 as? String) }
    #expect(events == ["permissionRevoked"])
  }
}

/// A lock that records what was asked of it instead of shielding anything.
@MainActor
private final class FakeLock: FocusLocking {
  struct Failure: Error {}

  var onPermissionRevoked: (() -> Void)?
  var grants = true
  var fails = false
  var picks: PickedApps?
  private(set) var lockedUntil: Date?
  private(set) var allowed: String?
  private(set) var pickedFrom: String?

  func requestPermission() async -> Bool { grants }

  func lock(until end: Date) throws {
    if fails { throw Failure() }
    lockedUntil = end
  }

  func unlock() { lockedUntil = nil }

  func allowApps(_ selection: String?) throws {
    if fails { throw Failure() }
    allowed = selection
  }

  func pickAllowedApps(from selection: String?) async throws -> PickedApps? {
    if fails { throw Failure() }
    pickedFrom = selection
    return picks
  }
}
