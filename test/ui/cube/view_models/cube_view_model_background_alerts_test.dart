import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The session-end alerts of the cube view model across the background
/// (#17, #18): whatever the app was doing when it left the foreground, the
/// session that ends while it is away is notified, and nothing else is.
void main() {
  late FakeClock clock;
  late FakeNotifications notifications;
  late FakeAlerts alerts;
  late CubeViewModel viewModel;

  /// The 5-minute break face, which a left flip from the Clock face lands on.
  final fiveMinutes = Face.defaults.first;

  final sessionStart = testNow.add(TimerArming.duration);

  /// The session the 5-minute face starts when its arm completes.
  final session = Session.start(fiveMinutes, at: sessionStart);

  setUp(() {
    clock = FakeClock(testNow);
    notifications = FakeNotifications();
    alerts = FakeAlerts();
    viewModel = CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(emptyPrefs())),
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

  void leave() => viewModel.appLifecycleChanged(AppLifecycleState.paused);

  void comeBack() => viewModel.appLifecycleChanged(AppLifecycleState.resumed);

  group('a session that ran out in the background', () {
    testAlerts('finishes on resume without chiming', (tester) async {
      await startFiveMinutes(tester);
      leave();
      clock.advance(const Duration(hours: 1));

      comeBack();

      expect(viewModel.timer, isA<TimerFinished>());
      expect(alerts.chimes, 0);
      expect(alerts.vibrations, isEmpty);
    });
  });

  group('an arm the app leaves before it completes', () {
    testAlerts('schedules the notification for the session it starts', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);
      await elapse(tester, const Duration(milliseconds: 500));

      leave();
      await tester.pump();

      expect(notifications.pending, session);
    });

    testAlerts('finishes silently if the session ended while away', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);
      leave();
      clock.advance(const Duration(hours: 1));

      comeBack();

      expect(viewModel.timer, TimerFinished(session));
      expect(alerts.chimes, 0);
      expect(alerts.vibrations, isEmpty);
    });

    testAlerts('runs with its notification pending if still going', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);
      leave();
      clock.advance(const Duration(minutes: 1));

      comeBack();
      await tester.pump();

      expect(viewModel.timer, TimerRunning(session));
      expect(notifications.pending, session);
    });

    testAlerts('cancels the notification if the arm is then flipped away', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);
      leave();
      clock.advance(const Duration(milliseconds: 500));
      comeBack();

      await flip(tester, FlipDirection.right);

      expect(viewModel.timer, const TimerIdle());
      expect(notifications.pending, isNull);
    });
  });

  group('coming back to a running session', () {
    testAlerts('reschedules its notification at the same end', (tester) async {
      await startFiveMinutes(tester);
      leave();
      clock.advance(const Duration(minutes: 1));

      comeBack();
      await tester.pump();

      // Rescheduling picks up an exact alarm allowed while away.
      expect(notifications.scheduled, [session, session]);
      expect(notifications.permissionRequests, 1);
    });

    testAlerts('leaves a paused session without a notification', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      viewModel.togglePause();
      leave();
      clock.advance(const Duration(minutes: 1));

      comeBack();
      await tester.pump();

      expect(notifications.scheduled, hasLength(1));
      expect(notifications.pending, isNull);
    });

    testAlerts('schedules nothing more once it has ended', (tester) async {
      await startFiveMinutes(tester);
      leave();
      clock.advance(const Duration(hours: 1));

      comeBack();
      await tester.pump();

      expect(notifications.scheduled, hasLength(1));
    });
  });
}
