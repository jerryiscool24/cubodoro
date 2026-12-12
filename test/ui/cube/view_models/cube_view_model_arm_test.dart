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

/// The arm of the cube view model (#15): landing on a duration face arms
/// it, and the arm starts a session unless the cube moves on first.
///
/// Time moves only when a test advances the [FakeClock]; frames are pumped
/// so the view model's ticker can look at it. Nothing sleeps.
void main() {
  late FakeClock clock;
  late FakeNotifications notifications;
  late CubeViewModel viewModel;
  late List<Session> stopped;

  /// The 5-minute face, which a left flip from the Clock face lands on.
  final fiveMinutes = Face.defaults.first;

  /// The 15-minute face, which a right flip from the Clock face lands on.
  final fifteenMinutes = Face.defaults[1];

  /// The cube's edge: 100 px of drag turns it a quarter-turn.
  const cubeSize = 200.0;

  setUp(() {
    clock = FakeClock(testNow);
    notifications = FakeNotifications();
    viewModel = CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(emptyPrefs())),
      haptics: FakeHaptics(),
      clock: clock,
      notifications: notifications,
      alerts: FakeAlerts(),
      settingsRepository: SettingsRepository(
        database: deviceDatabase(emptyPrefs()),
      ),
      sessionRepository: SessionRepository(
        database: deviceDatabase(memoryPrefs()),
        clock: clock,
      ),
    );
    stopped = [];
    viewModel.stopped.listen(stopped.add);
  });

  /// A widget test that disposes the view model at the end of [body], so
  /// its ticker is not left running past the test.
  void testTimer(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  /// Flips in [direction] and lets the snap and squash finish, without
  /// moving the clock.
  Future<void> flip(WidgetTester tester, FlipDirection direction) async {
    viewModel.flip(direction);
    await tester.pumpUntilCubeRests(viewModel);
  }

  /// Moves the clock on by [duration] and pumps a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Arms the 5-minute face and lets the arm complete, so its session
  /// starts at [testNow] plus the arm.
  Future<void> startFiveMinutes(WidgetTester tester) async {
    await flip(tester, FlipDirection.left);
    await elapse(tester, TimerArming.duration);
  }

  final sessionStart = testNow.add(TimerArming.duration);

  group('landing on a duration face', () {
    testTimer('arms it', (tester) async {
      await flip(tester, FlipDirection.left);

      expect(viewModel.timer, TimerArming(face: fiveMinutes, since: testNow));
    });

    testTimer('shows its full length and an unlit ring', (tester) async {
      await flip(tester, FlipDirection.left);

      expect(viewModel.remaining.value, const Duration(minutes: 5));
      expect(viewModel.ringLit.value, 0);
    });

    testTimer('lights the ring as the arm goes on', (tester) async {
      await flip(tester, FlipDirection.left);

      await elapse(tester, const Duration(milliseconds: 750));

      expect(viewModel.ringLit.value, 0.5);
      expect(viewModel.timer, isA<TimerArming>());
    });

    testTimer('starts the session after 1.5 s', (tester) async {
      await startFiveMinutes(tester);

      expect(
        viewModel.timer,
        TimerRunning(Session.start(fiveMinutes, at: sessionStart)),
      );
    });

    testTimer('notifies listeners when the session starts', (tester) async {
      await flip(tester, FlipDirection.left);
      var notified = 0;
      viewModel.addListener(() => notified++);

      await elapse(tester, const Duration(milliseconds: 500));
      expect(notified, 0, reason: 'the arm moving on is not a new state');

      await elapse(tester, const Duration(seconds: 1));
      expect(notified, 1);
    });
  });

  group('flipping away during the arm', () {
    testTimer('to the Clock face at 1.4 s cancels without starting', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);
      clock.advance(const Duration(milliseconds: 1400));

      await flip(tester, FlipDirection.right);
      await elapse(tester, const Duration(seconds: 5));

      expect(viewModel.timer, const TimerIdle());
      expect(viewModel.ringLit.value, 0);
    });

    testTimer('to another duration face arms that one afresh', (tester) async {
      await flip(tester, FlipDirection.left);
      clock.advance(const Duration(milliseconds: 1400));
      await flip(tester, FlipDirection.right);
      await flip(tester, FlipDirection.right);

      expect(
        viewModel.timer,
        TimerArming(
          face: fifteenMinutes,
          since: testNow.add(const Duration(milliseconds: 1400)),
        ),
      );

      await elapse(tester, const Duration(milliseconds: 200));
      expect(viewModel.timer, isA<TimerArming>(), reason: 'arm restarted');
    });
  });

  group('moving the cube during the arm', () {
    testTimer('a drag cancels it at once', (tester) async {
      await flip(tester, FlipDirection.left);
      await elapse(tester, const Duration(milliseconds: 1200));

      viewModel
        ..dragStart(cubeSize: cubeSize)
        ..dragUpdate(const Offset(-150, 0));
      await elapse(tester, const Duration(milliseconds: 500));

      expect(viewModel.timer, const TimerIdle());
      expect(viewModel.ringLit.value, 0);
    });

    testTimer('a swipe landing after the arm would end starts nothing', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);
      await elapse(tester, const Duration(milliseconds: 1200));

      viewModel
        ..dragStart(cubeSize: cubeSize)
        ..dragUpdate(const Offset(-150, 0));
      await elapse(tester, const Duration(milliseconds: 500));
      viewModel.dragEnd(Offset.zero);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.timer, isA<TimerArming>());
      expect((viewModel.timer as TimerArming).since, clock.now());
      expect(stopped, isEmpty);
      expect(notifications.scheduled, isEmpty);
      expect(notifications.permissionRequests, 0);
    });

    testTimer('a flip landing after the arm would end starts nothing', (
      tester,
    ) async {
      await flip(tester, FlipDirection.left);
      await elapse(tester, const Duration(milliseconds: 1200));

      viewModel.flip(FlipDirection.left);
      await elapse(tester, const Duration(milliseconds: 500));
      await tester.pumpUntilCubeRests(viewModel);

      expect(stopped, isEmpty);
      expect(notifications.scheduled, isEmpty);
    });

    testTimer('a drag that springs back arms the face afresh', (tester) async {
      await flip(tester, FlipDirection.left);
      await elapse(tester, const Duration(milliseconds: 1200));

      viewModel
        ..dragStart(cubeSize: cubeSize)
        ..dragUpdate(const Offset(-20, 0));
      await elapse(tester, const Duration(seconds: 1));
      viewModel.dragEnd(Offset.zero);
      await tester.pumpUntilCubeRests(viewModel);

      expect(
        viewModel.timer,
        TimerArming(face: fiveMinutes, since: clock.now()),
      );
    });

    testTimer('a drag that is cancelled arms the face afresh', (tester) async {
      await flip(tester, FlipDirection.left);
      viewModel
        ..dragStart(cubeSize: cubeSize)
        ..dragUpdate(const Offset(-40, 0));
      await elapse(tester, const Duration(seconds: 1));

      viewModel.dragCancel();

      expect(
        viewModel.timer,
        TimerArming(face: fiveMinutes, since: clock.now()),
      );
    });

    testTimer('a drag leaves a running session alone', (tester) async {
      await startFiveMinutes(tester);

      viewModel
        ..dragStart(cubeSize: cubeSize)
        ..dragUpdate(const Offset(-20, 0));
      await elapse(tester, const Duration(seconds: 1));

      expect(viewModel.timer, isA<TimerRunning>());
    });
  });
}
