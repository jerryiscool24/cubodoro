import ManagedSettings

@available(iOS 16.0, *)
extension ManagedSettingsStore.Name {
  /// The store holding Focus lock's shield, shared by the app, which puts it
  /// up, and the monitor, which takes it down.
  static let focusLock = Self("focusLock")
}
