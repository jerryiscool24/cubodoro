import 'package:cubodoro/data/services/system_notifications.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/helpers.dart';

class _MockPlugin extends Mock implements FlutterLocalNotificationsPlugin;

class _MockAndroid extends Mock
    implements AndroidFlutterLocalNotificationsPlugin;

class _MockIos extends Mock implements IOSFlutterLocalNotificationsPlugin;

/// Asking for permission to post session-end notifications.
void main() {
  late _MockPlugin plugin;
  late _MockAndroid android;
  late MockSharedPreferencesAsync prefs;
  late SystemNotifications notifications;

  setUpAll(() {
    registerFallbackValue(tz.TZDateTime.utc(2026));
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(AndroidScheduleMode.exact);
    registerFallbackValue(const InitializationSettings());
  });

  setUp(() {
    plugin = _MockPlugin();
    android = _MockAndroid();
    prefs = MockSharedPreferencesAsync();
    when(() => plugin.initialize(settings: any(named: 'settings')))
        .thenAnswer((_) async => true);
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(android);
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(null);
    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
        title: any(named: 'title'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async {});
    when(() => plugin.cancel(id: any(named: 'id'))).thenAnswer((_) async {});
    when(android.canScheduleExactNotifications).thenAnswer((_) async => true);
    when(android.requestNotificationsPermission).thenAnswer((_) async => true);
    when(android.requestExactAlarmsPermission).thenAnswer((_) async => true);
    when(() => prefs.getBool(any())).thenAnswer((_) async => null);
    when(() => prefs.setBool(any(), any())).thenAnswer((_) async {});
    notifications = SystemNotifications(
      prefs: prefs,
      plugin: plugin,
      strings: lookupAppLocalizations(const Locale('en')),
    );
  });

  test('initialising asks for no permission', () async {
    await notifications.cancelSessionEnd();

    final settings =
        verify(() => plugin.initialize(settings: captureAny(named: 'settings')))
                .captured
                .single
            as InitializationSettings;
    expect(settings.iOS!.requestAlertPermission, isFalse);
    expect(settings.iOS!.requestSoundPermission, isFalse);
    expect(settings.iOS!.requestBadgePermission, isFalse);
    verifyNever(android.requestNotificationsPermission);
  });

  group('requesting permission', () {
    test('on Android asks to post notifications and remembers it', () async {
      final result = await notifications.requestPermission();

      expect(result.isSuccess, isTrue);
      verify(android.requestNotificationsPermission).called(1);
      verifyNever(android.requestExactAlarmsPermission);
      verify(() => prefs.setBool(SystemNotifications.permissionAskedKey, true))
          .called(1);
    });

    test('on Android 12+ asks for exact alarms if not allowed', () async {
      when(android.canScheduleExactNotifications)
          .thenAnswer((_) async => false);

      await notifications.requestPermission();

      verify(android.requestExactAlarmsPermission).called(1);
    });

    test('on iOS asks to alert and play sounds', () async {
      final ios = _MockIos();
      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(ios);
      when(
        () => plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(null);
      when(
        () => ios.requestPermissions(
          alert: any(named: 'alert'),
          sound: any(named: 'sound'),
        ),
      ).thenAnswer((_) async => true);

      await notifications.requestPermission();

      verify(() => ios.requestPermissions(alert: true, sound: true)).called(1);
    });

    test('asks nothing once it has asked before', () async {
      when(() => prefs.getBool(SystemNotifications.permissionAskedKey))
          .thenAnswer((_) async => true);

      final result = await notifications.requestPermission();

      expect(result.isSuccess, isTrue);
      verifyNever(android.requestNotificationsPermission);
      verifyNever(android.requestExactAlarmsPermission);
    });
  });
}
