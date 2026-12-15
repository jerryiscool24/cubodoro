import Flutter

/// The iOS side of the Focus lock channel: turns calls into `FocusLocking`
/// calls and their outcome into answers and events.
@MainActor
final class FocusLockHandler: NSObject, @preconcurrency FlutterStreamHandler {
  private let lock: FocusLocking?
  private var sink: FlutterEventSink?
  private var hasUnsentRevocation = false

  /// Answers for `lock`, or as a device that can't lock if it is nil.
  init(lock: FocusLocking?) {
    self.lock = lock
    super.init()
    lock?.onPermissionRevoked = { [weak self] in self?.sendRevocation() }
  }

  /// Puts the handler on the channel of `messenger`, which keeps it alive.
  func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(
      name: FocusLockContract.methods, binaryMessenger: messenger
    ).setMethodCallHandler { call, result in self.handle(call, result) }
    FlutterEventChannel(
      name: FocusLockContract.events, binaryMessenger: messenger
    ).setStreamHandler(self)
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if call.method == FocusLockContract.isSupported { return result(lock != nil) }
    guard let lock else { return result(failure("Not supported")) }
    let payload = call.arguments as? [String: Any]
    let selection = payload?[FocusLockContract.selection] as? String
    switch call.method {
    case FocusLockContract.requestPermission:
      Task { result(await lock.requestPermission()) }
    case FocusLockContract.lock:
      guard let millis = payload?[FocusLockContract.untilMillis] as? Int64 else {
        return result(failure("No end time"))
      }
      let end = Date(timeIntervalSince1970: TimeInterval(millis) / 1000)
      answer(result) { try lock.lock(until: end) }
    case FocusLockContract.unlock:
      answer(result) { lock.unlock() }
    case FocusLockContract.allowApps:
      answer(result) { try lock.allowApps(selection) }
    case FocusLockContract.pickAllowedApps:
      Task { await pick(from: selection, with: lock, result) }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func onListen(
    withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    sink = events
    if hasUnsentRevocation { sendRevocation() }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  /// Sends the event now, or on listening if nobody is.
  private func sendRevocation() {
    hasUnsentRevocation = sink == nil
    sink?(FocusLockContract.permissionRevoked)
  }

  private func answer(_ result: FlutterResult, _ body: () throws -> Void) {
    do {
      try body()
      result(nil)
    } catch {
      result(failure("\(error)"))
    }
  }

  private func pick(
    from selection: String?, with lock: FocusLocking, _ result: FlutterResult
  ) async {
    do {
      let picked = try await lock.pickAllowedApps(from: selection)
      result(
        picked.map {
          [FocusLockContract.selection: $0.selection, FocusLockContract.count: $0.count]
            as [String: Any]
        })
    } catch {
      result(failure("\(error)"))
    }
  }

  private func failure(_ message: String) -> FlutterError {
    FlutterError(code: "focusLock", message: message, details: nil)
  }
}
