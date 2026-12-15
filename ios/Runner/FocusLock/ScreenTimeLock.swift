import Combine
import DeviceActivity
import FamilyControls
import ManagedSettings
import UIKit

/// Focus lock with Screen Time: shields every app but Cubodoro, which the
/// system exempts, and the allow list.
///
/// The shield outlives the app, so it only goes up once the Device Activity
/// Monitor is set to take it down at the session's end.
@available(iOS 16.0, *)
@MainActor
final class ScreenTimeLock: FocusLocking {
  var onPermissionRevoked: (() -> Void)? {
    didSet { checkPermission() }
  }

  private let permission = AuthorizationCenter.shared
  private let monitor = DeviceActivityCenter()
  private var allowed: Set<ApplicationToken> = []
  private var watch = RevocationWatch()
  private var observers: Set<AnyCancellable> = []

  /// Starts with nothing shielded: a session ends with the app, so a shield
  /// still up was left by one that was killed, with the monitor late.
  init() {
    unlock()
    // The status is not always published while the app runs, so it is read
    // again whenever the app comes back to the front.
    permission.$authorizationStatus
      .receive(on: DispatchQueue.main)
      .sink { [weak self] status in self?.check(status) }
      .store(in: &observers)
    NotificationCenter.default
      .publisher(for: UIApplication.didBecomeActiveNotification)
      .sink { [weak self] _ in self?.checkPermission() }
      .store(in: &observers)
  }

  func requestPermission() async -> Bool {
    do {
      try await permission.requestAuthorization(for: .individual)
      // Not taken as seen given: the status may still lag behind, and would
      // then read as taken back.
      checkPermission()
      return true
    } catch {
      // A refusal is an error too, and leaves the status undetermined.
      NSLog("Focus lock: no Screen Time permission (\(error))")
      return false
    }
  }

  func lock(until end: Date) throws {
    FocusLockEnd().save(end)
    let window = MonitoringWindow(until: end, now: Date())
    do {
      try monitor.startMonitoring(
        .focusLock,
        during: DeviceActivitySchedule(
          intervalStart: window.start, intervalEnd: window.end, repeats: false))
    } catch {
      unlock()
      if case DeviceActivityCenter.MonitoringError.unauthorized = error {
        onPermissionRevoked?()
      }
      throw error
    }
    ManagedSettingsStore(named: .focusLock).shield.applicationCategories =
      .all(except: allowed)
  }

  func unlock() {
    ManagedSettingsStore(named: .focusLock).clearAllSettings()
    FocusLockEnd().save(nil)
    monitor.stopMonitoring([.focusLock])
  }

  func allowApps(_ selection: String?) throws {
    allowed = []
    allowed = try FamilyActivitySelection(encoded: selection).applicationTokens
  }

  func pickAllowedApps(from selection: String?) async throws -> PickedApps? {
    // One that can't be read any more starts from nothing.
    let start =
      (try? FamilyActivitySelection(encoded: selection))
      ?? FamilyActivitySelection(includeEntireCategory: true)
    guard let picked = try await AllowListPicker.present(on: start) else { return nil }
    return PickedApps(
      selection: try picked.encoded(), count: picked.applicationTokens.count)
  }

  private func checkPermission() { check(permission.authorizationStatus) }

  private func check(_ status: AuthorizationStatus) {
    if watch.isRevoked(by: status) { onPermissionRevoked?() }
  }
}

@available(iOS 16.0, *)
extension DeviceActivityName {
  /// The one activity Focus lock has monitored: a session until its end.
  static let focusLock = Self("focusLock")
}
