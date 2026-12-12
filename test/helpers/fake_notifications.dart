import 'dart:async';

import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/timer/session.dart';

/// A [Notifications] for tests: records what would be scheduled instead of
/// touching the platform.
final class FakeNotifications implements Notifications {
  /// How many times permission was asked for.
  int permissionRequests = 0;

  /// Every session a notification was scheduled for, in order.
  final scheduled = <Session>[];

  /// How many times the pending notification was cancelled.
  int cancels = 0;

  /// The session whose notification is pending, or null if none is.
  Session? pending;

  /// When set, permission requests wait for this to complete, as when the
  /// user has the system dialog open.
  Completer<void>? permissionDialog;

  @override
  Future<ServiceResult<void>> requestPermission() async {
    permissionRequests++;
    await permissionDialog?.future;
    return const ServiceSuccess(null);
  }

  @override
  Future<ServiceResult<AlarmPrecision>> scheduleSessionEnd(
    Session session,
  ) async {
    scheduled.add(session);
    pending = session;
    return const ServiceSuccess(AlarmPrecision.exact);
  }

  @override
  Future<ServiceResult<void>> cancelSessionEnd() async {
    cancels++;
    pending = null;
    return const ServiceSuccess(null);
  }
}
