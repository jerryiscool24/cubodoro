import 'dart:async';

import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/data/services/system_notifications.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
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

void main() {
  late _MockPlugin plugin;
  late _MockAndroid android;
  late MockSharedPreferencesAsync prefs;
  late SystemNotifications notifications;

  final breakFace = Face.defaults.first;
  final focusFace = Face.defaults.firstWhere((f) => f.kind == FaceKind.focus);
  final breakSession = Session.start(breakFace, at: testNow);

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

  /// The arguments of the one `zonedSchedule` call.
  Map<Symbol, dynamic> scheduledCall() {
    final call = verify(
      () => plugin.zonedSchedule(
        id: captureAny(named: 'id'),
        scheduledDate: captureAny(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: captureAny(named: 'androidScheduleMode'),
        title: captureAny(named: 'title'),
        body: captureAny(named: 'body'),
      ),
    )..called(1);
    final [id, date, mode, title, body] = call.captured;
    return {#id: id, #date: date, #mode: mode, #title: title, #body: body};
  }

  group('scheduling a session end', () {
    test('posts at the session end with an exact alarm if allowed', () async {
      final result = await notifications.scheduleSessionEnd(breakSession);

      expect(result, isA<ServiceSuccess<AlarmPrecision>>());
      expect(
        (result as ServiceSuccess<AlarmPrecision>).value,
        AlarmPrecision.exact,
      );
      final call = scheduledCall();
      expect(call[#id], SystemNotifications.sessionEndId);
      expect(
        (call[#date] as tz.TZDateTime).isAtSameMomentAs(breakSession.endsAt),
        isTrue,
      );
      expect(call[#mode], AndroidScheduleMode.exactAllowWhileIdle);
    });

    test(
      'falls back to an inexact alarm when exact ones are not allowed',
      () async {
        when(android.canScheduleExactNotifications)
            .thenAnswer((_) async => false);

        final result = await notifications.scheduleSessionEnd(breakSession);

        expect(
          (result as ServiceSuccess<AlarmPrecision>).value,
          AlarmPrecision.inexact,
        );
        expect(
          scheduledCall()[#mode],
          AndroidScheduleMode.inexactAllowWhileIdle,
        );
      },
    );

    test('says a break is over', () async {
      await notifications.scheduleSessionEnd(breakSession);

      final call = scheduledCall();
      expect(call[#title], 'Break over');
      expect(call[#body], 'Time to focus.');
    });

    test('says a focus session is over', () async {
      await notifications.scheduleSessionEnd(
        Session.start(focusFace, at: testNow),
      );

      final call = scheduledCall();
      expect(call[#title], 'Focus session over');
      expect(call[#body], 'Time for a break.');
    });

    test('returns a platform error as a failure instead of throwing', () async {
      when(
        () => plugin.zonedSchedule(
          id: any(named: 'id'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        ),
      ).thenThrow(PlatformException(code: 'error'));

      final result = await notifications.scheduleSessionEnd(breakSession);

      expect(result, isA<ServiceFailure<AlarmPrecision>>());
      expect(
        (result as ServiceFailure<AlarmPrecision>).error,
        isA<PlatformException>(),
      );
    });
  });

  group('scheduling then cancelling straight away', () {
    test('cancels after the schedule, so nothing is left pending', () async {
      final exactCheck = Completer<bool?>();
      when(android.canScheduleExactNotifications)
          .thenAnswer((_) => exactCheck.future);

      final scheduling = notifications.scheduleSessionEnd(breakSession);
      final cancelling = notifications.cancelSessionEnd();
      exactCheck.complete(true);
      await Future.wait([scheduling, cancelling]);

      verifyInOrder([
        () => plugin.zonedSchedule(
          id: any(named: 'id'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        ),
        () => plugin.cancel(id: SystemNotifications.sessionEndId),
      ]);
    });

    test('a failed schedule does not hold up the cancel', () async {
      when(android.canScheduleExactNotifications)
          .thenThrow(PlatformException(code: 'error'));

      final scheduled = await notifications.scheduleSessionEnd(breakSession);
      final cancelled = await notifications.cancelSessionEnd();

      expect(scheduled, isA<ServiceFailure<AlarmPrecision>>());
      expect(cancelled.isSuccess, isTrue);
    });
  });

  test('is not shown by iOS while the app is open', () async {
    await notifications.scheduleSessionEnd(breakSession);

    final details =
        verify(
              () => plugin.zonedSchedule(
                id: any(named: 'id'),
                scheduledDate: any(named: 'scheduledDate'),
                notificationDetails: captureAny(named: 'notificationDetails'),
                androidScheduleMode: any(named: 'androidScheduleMode'),
                title: any(named: 'title'),
                body: any(named: 'body'),
              ),
            ).captured.single
            as NotificationDetails;
    // The in-app chime covers a session that ends with the app open.
    expect(details.iOS?.presentAlert, isFalse);
    expect(details.iOS?.presentBanner, isFalse);
    expect(details.iOS?.presentList, isFalse);
    expect(details.iOS?.presentSound, isFalse);
  });

  test('cancelling removes the session-end notification', () async {
    final result = await notifications.cancelSessionEnd();

    expect(result.isSuccess, isTrue);
    verify(() => plugin.cancel(id: SystemNotifications.sessionEndId)).called(1);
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
