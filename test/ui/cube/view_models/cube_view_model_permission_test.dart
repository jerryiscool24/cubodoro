import 'dart:async';

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// Notification permission in the cube view model (#18): asked for once,
/// when the first session starts, and answered before scheduling.
void main() {
  late FakeClock clock;
  late FakeNotifications notifications;
  late FakeAlerts alerts;
  late CubeViewModel viewModel;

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

  group('notification permission', () {
    testAlerts('is not asked for at launch', (tester) async {
      await tester.pump();

      expect(notifications.permissionRequests, 0);
    });

    testAlerts('is not asked for while the first face only arms', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);

      expect(notifications.permissionRequests, 0);
    });

    testAlerts('is asked for once, on the first session start', (tester) async {
      await startFiveMinutes(tester);
      expect(notifications.permissionRequests, 1);

      await flip(tester, FlipDirection.right);
      await startFiveMinutes(tester);
      viewModel
        ..togglePause()
        ..togglePause();

      expect(notifications.permissionRequests, 1);
      expect(notifications.scheduled, hasLength(3));
    });

    testAlerts('is answered before the notification is scheduled', (
      tester,
    ) async {
      notifications.permissionDialog = Completer();

      await startFiveMinutes(tester);
      expect(notifications.scheduled, isEmpty);

      notifications.permissionDialog!.complete();
      await tester.pump();

      expect(notifications.pending, isA<Session>());
    });

    testAlerts('schedules nothing if the session was paused meanwhile', (
      tester,
    ) async {
      notifications.permissionDialog = Completer();
      await startFiveMinutes(tester);

      viewModel.togglePause();
      notifications.permissionDialog!.complete();
      await tester.pump();

      expect(notifications.pending, isNull);
    });
  });
}
