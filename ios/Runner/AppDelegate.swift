import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Lets flutter_local_notifications decide how a session-end notification
    // is presented while the app is open.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerFocusLock(with: engineBridge.applicationRegistrar.messenger())
  }

  /// Screen Time can be asked for and shielded by the app itself from iOS 16.
  private func registerFocusLock(with messenger: FlutterBinaryMessenger) {
    if #available(iOS 16.0, *) {
      FocusLockHandler(lock: ScreenTimeLock()).register(with: messenger)
    } else {
      FocusLockHandler(lock: nil).register(with: messenger)
    }
  }
}
