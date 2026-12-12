import 'dart:convert';

import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/session_end.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The session-end alerts of the cube view model (#18): a notification is
/// scheduled for each running session and cancelled when it stops or
/// pauses; a session that ends with the app open chimes and vibrates.
void main() {
  late FakeClock clock;
  late FakeNotifications notifications;
  late FakeAlerts alerts;
  late CubeViewModel viewModel;

  /// The 5-minute break face, which a left flip from the Clock face lands on.
  final fiveMinutes = Face.defaults.first;

  final sessionStart = testNow.add(TimerArming.duration);

  CubeViewModel build({MockSharedPreferencesAsync? prefs}) => CubeViewModel(
    facesRepository: FacesRepository(
      database: deviceDatabase(prefs ?? emptyPrefs()),
    ),
    haptics: FakeHaptics(),
    clock: clock,
    notifications: notifications,
    alerts: alerts,
    settingsRepository: SettingsRepository(
      database: deviceDatabase(emptyPrefs()),
    ),
    sessionRepository: SessionRepository(
      database: deviceDatabase(memoryPrefs()),
      clock: clock,
    ),
  );

  setUp(() {
    clock = FakeClock(testNow);
    notifications = FakeNotifications();
    alerts = FakeAlerts();
    viewModel = build();
  });

  /// A widget test that disposes the view model at the end of [body].
  void testAlerts(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  Future<void> flip(WidgetTester tester, FlipDirection direction) async {
    viewModel.flip(direction);
    await tester.pumpUntilCubeRests(viewModel);
  }

  /// Moves the clock on by [duration] and pumps a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Arms the 5-minute face and lets the arm complete.
  Future<void> startFiveMinutes(WidgetTester tester) async {
    await flip(tester, FlipDirection.left);
    await elapse(tester, TimerArming.duration);
  }

  group('starting a session', () {
    testAlerts('schedules a notification at its end', (tester) async {
      await startFiveMinutes(tester);

      final session = Session.start(fiveMinutes, at: sessionStart);
      expect(notifications.pending, session);
      expect(
        notifications.pending!.endsAt,
        sessionStart.add(const Duration(minutes: 5)),
      );
    });

    testAlerts('schedules nothing while the face only arms', (tester) async {
      await flip(tester, FlipDirection.left);
      await elapse(tester, const Duration(milliseconds: 1400));

      expect(notifications.scheduled, isEmpty);
    });
  });

  group('stopping a session', () {
    testAlerts('on the Clock face cancels its notification', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1));

      await flip(tester, FlipDirection.right);

      expect(viewModel.timer, const TimerIdle());
      expect(notifications.pending, isNull);
    });

    testAlerts('while paused cancels nothing new and schedules nothing', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      viewModel.togglePause();

      await flip(tester, FlipDirection.right);

      expect(notifications.pending, isNull);
      expect(notifications.scheduled, hasLength(1));
    });

    testAlerts('by landing on another face leaves no notification', (
      tester,
    ) async {
      await startFiveMinutes(tester);

      await flip(tester, FlipDirection.left);

      expect(viewModel.timer, isA<TimerArming>());
      expect(notifications.pending, isNull);
    });
  });

  group('pausing and resuming', () {
    testAlerts('pausing cancels the notification', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 2));

      viewModel.togglePause();

      expect(notifications.pending, isNull);
    });

    testAlerts('resuming reschedules it at the new end', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 2));
      viewModel.togglePause();
      await elapse(tester, const Duration(minutes: 10));

      viewModel.togglePause();

      // 3 minutes were left at the pause; the session resumes 12 minutes in.
      final resumedAt = sessionStart.add(const Duration(minutes: 12));
      expect(
        notifications.pending?.endsAt,
        resumedAt.add(const Duration(minutes: 3)),
      );
      expect(notifications.scheduled, hasLength(2));
    });
  });

  group('a session that runs out with the app open', () {
    testAlerts('chimes and vibrates break-over for a break', (tester) async {
      await startFiveMinutes(tester);

      await elapse(tester, const Duration(minutes: 5));

      expect(viewModel.timer, isA<TimerFinished>());
      expect(alerts.chimes, 1);
      expect(alerts.vibrations, [SessionEnd.breakOver]);
    });

    testAlerts('vibrates focus-over for a focus session', (tester) async {
      viewModel.dispose();
      viewModel = build(prefs: _focusFirstPrefs());
      await tester.pump();

      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1));

      expect(viewModel.timer, isA<TimerFinished>());
      expect(alerts.vibrations, [SessionEnd.focusOver]);
    });

    testAlerts('clears its notification, which the chime replaces', (
      tester,
    ) async {
      await startFiveMinutes(tester);

      await elapse(tester, const Duration(minutes: 5));

      expect(notifications.pending, isNull);
    });

    testAlerts('alerts once, however many frames follow', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 5));

      await elapse(tester, const Duration(seconds: 1));
      await elapse(tester, const Duration(seconds: 1));

      expect(alerts.chimes, 1);
      expect(alerts.vibrations, hasLength(1));
    });

    testAlerts('nothing chimes before the end', (tester) async {
      await startFiveMinutes(tester);

      await elapse(tester, const Duration(minutes: 4, seconds: 59));

      expect(alerts.chimes, 0);
      expect(alerts.vibrations, isEmpty);
    });
  });

  group('launching', () {
    testAlerts('cancels any notification left scheduled', (tester) async {
      await tester.pump();

      expect(notifications.cancels, 1);
      expect(notifications.scheduled, isEmpty);
    });
  });
}

/// Storage whose first face (a left flip from the Clock face) is a 1-minute
/// focus face.
MockSharedPreferencesAsync _focusFirstPrefs() {
  final focus = Face(
    slot: Face.defaults.first.slot,
    minutes: 1,
    label: '1',
    ringColor: Face.defaults.first.ringColor,
    kind: FaceKind.focus,
  );
  return memoryPrefs({
    Phase1Keys.faces: jsonEncode([
      {
        'slot': focus.slot.name,
        'minutes': focus.minutes,
        'label': focus.label,
        'ringColor': focus.ringColor,
        'kind': focus.kind.name,
      },
    ]),
  });
}
