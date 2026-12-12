import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/timer/session.dart';

/// How precisely a notification was scheduled.
enum AlarmPrecision {
  /// At the exact moment, even when the device is idle.
  exact,

  /// Around the moment: the system may deliver it a little late. Used on
  /// Android 12+ when the user has not allowed exact alarms.
  inexact,
}

/// The local notification that tells the user a session is over.
///
/// At most one is ever pending: scheduling replaces it. Everything that
/// schedules notifications takes a [Notifications] by constructor, so tests
/// can swap in a fake. The real implementation is `SystemNotifications`.
/// Platform errors come back as a [ServiceFailure], never thrown.
abstract interface class Notifications {
  /// Asks the user for permission to post notifications (and, on Android
  /// 12+, to use exact alarms).
  Future<ServiceResult<void>> requestPermission();

  /// Schedules the notification for when [session] ends, replacing any
  /// pending one.
  Future<ServiceResult<AlarmPrecision>> scheduleSessionEnd(Session session);

  /// Cancels the pending notification, if any.
  Future<ServiceResult<void>> cancelSessionEnd();
}
