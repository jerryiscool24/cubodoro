import DeviceActivity
import Foundation
import ManagedSettings

/// Takes the shield down at the session's end, even if the app was killed.
final class MonitorExtension: DeviceActivityMonitor {
  override func intervalDidEnd(for activity: DeviceActivityName) {
    super.intervalDidEnd(for: activity)
    // The system also calls this when a newer lock replaces the one that was
    // watched: that lock's end is still to come, and its shield stays up.
    guard FocusLockEnd().isOver(at: Date()) else { return }
    ManagedSettingsStore(named: .focusLock).clearAllSettings()
  }
}
