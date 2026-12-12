import 'dart:ui' show PlatformDispatcher;

import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart' show basicLocaleListResolution;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// The real [Notifications], backed by `flutter_local_notifications`.
///
/// The session-end notification is scheduled at the session's end as an
/// absolute UTC instant, so no time-zone database or device zone lookup is
/// needed. On Android 12+ it uses an exact alarm when the user allows one
/// and an inexact alarm otherwise. The plugin is initialised on first use,
/// without asking for any permission: that waits for [requestPermission].
final class SystemNotifications implements Notifications {
  /// Creates the service. [plugin] and [strings] are for tests; by default
  /// the plugin singleton and the device locale's strings are used.
  /// `prefs` remembers that permission has been asked for.
  new({
    required this._prefs,
    FlutterLocalNotificationsPlugin? plugin,
    AppLocalizations? strings,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _strings = strings ?? _deviceStrings();

  /// The id of the one session-end notification.
  static const sessionEndId = 0;

  /// The Android channel session-end notifications are posted on.
  static const channelId = 'session_end';

  /// The storage key set once permission has been asked for.
  static const permissionAskedKey = 'notificationPermissionAsked';

  static const _name = 'SystemNotifications';

  final SharedPreferencesAsync _prefs;
  final FlutterLocalNotificationsPlugin _plugin;
  final AppLocalizations _strings;
  bool _initialized = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  /// Asks once per install: later calls do nothing, so a user who declined
  /// is not asked again on every launch.
  @override
  Future<ServiceResult<void>> requestPermission() =>
      guardService(_name, () async {
        if (await _prefs.getBool(permissionAskedKey) ?? false) return;
        await _initialize();
        await _ios?.requestPermissions(alert: true, sound: true);
        final android = _android;
        if (android != null) {
          await android.requestNotificationsPermission();
          if (!(await android.canScheduleExactNotifications() ?? true)) {
            await android.requestExactAlarmsPermission();
          }
        }
        await _prefs.setBool(permissionAskedKey, true);
      });

  @override
  Future<ServiceResult<AlarmPrecision>> scheduleSessionEnd(Session session) =>
      guardService(_name, () async {
        await _initialize();
        final exact = await _android?.canScheduleExactNotifications() ?? true;
        final (title, body) = switch (session.face.kind) {
          FaceKind.focus => (
            _strings.notificationFocusOverTitle,
            _strings.notificationFocusOverBody,
          ),
          FaceKind.breakTime => (
            _strings.notificationBreakOverTitle,
            _strings.notificationBreakOverBody,
          ),
        };
        await _plugin.zonedSchedule(
          id: sessionEndId,
          scheduledDate: tz.TZDateTime.from(session.endsAt, tz.UTC),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              _strings.notificationChannelName,
              channelDescription: _strings.notificationChannelDescription,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
        );
        return exact ? AlarmPrecision.exact : AlarmPrecision.inexact;
      });

  @override
  Future<ServiceResult<void>> cancelSessionEnd() =>
      guardService(_name, () async {
        await _initialize();
        await _plugin.cancel(id: sessionEndId);
      });

  Future<void> _initialize() async {
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Ask nothing at launch: permission waits for the first session.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  static AppLocalizations _deviceStrings() => lookupAppLocalizations(
    basicLocaleListResolution(
      PlatformDispatcher.instance.locales,
      AppLocalizations.supportedLocales,
    ),
  );
}
