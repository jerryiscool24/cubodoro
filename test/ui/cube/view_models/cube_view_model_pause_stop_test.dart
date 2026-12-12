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

/// Pausing and stopping in the cube view model (#16): a tap pauses or
/// resumes the running face, and flipping away stops its session.
///
/// Time moves only when a test advances the [FakeClock]; frames are pumped
/// so the view model's ticker can look at it. Nothing sleeps.
void main() {
  late FakeClock clock;
  late CubeViewModel viewModel;

  /// The 5-minute face, which a left flip from the Clock face lands on.
  final fiveMinutes = Face.defaults.first;

  /// The 15-minute face, which a right flip from the Clock face lands on.
  final fifteenMinutes = Face.defaults[1];

  setUp(() {
    clock = FakeClock(testNow);
    viewModel = CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(emptyPrefs())),
      haptics: FakeHaptics(),
      clock: clock,
      notifications: FakeNotifications(),
      alerts: FakeAlerts(),
      settingsRepository: SettingsRepository(
        database: deviceDatabase(emptyPrefs()),
      ),
      sessionRepository: SessionRepository(
        database: deviceDatabase(memoryPrefs()),
        clock: clock,
      ),
    );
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

  group('tapping', () {
    testTimer('the running face pauses it, holding its time', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1, seconds: 15));

      viewModel.togglePause();
      await elapse(tester, const Duration(minutes: 10));

      expect(
        viewModel.timer,
        TimerPaused(
          Session.start(
            fiveMinutes,
            at: sessionStart,
          ).pauseAt(sessionStart.add(const Duration(minutes: 1, seconds: 15))),
        ),
      );
      expect(
        viewModel.remaining.value,
        const Duration(minutes: 3, seconds: 45),
      );
      expect(viewModel.ringLit.value, 0.75);
    });

    testTimer('a paused face does not tick', (tester) async {
      await startFiveMinutes(tester);
      viewModel.togglePause();

      await tester.pump();

      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testTimer('the paused face resumes it with the time it had left', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1, seconds: 15));
      viewModel.togglePause();
      await elapse(tester, const Duration(minutes: 10));

      viewModel.togglePause();
      expect(viewModel.timer, isA<TimerRunning>());
      expect(
        viewModel.remaining.value,
        const Duration(minutes: 3, seconds: 45),
      );

      await elapse(tester, const Duration(minutes: 1));
      expect(
        viewModel.remaining.value,
        const Duration(minutes: 2, seconds: 45),
      );

      await elapse(tester, const Duration(minutes: 2, seconds: 45));
      expect(viewModel.timer, isA<TimerFinished>());
    });

    testTimer('does nothing unless a session is running or paused', (
      tester,
    ) async {
      viewModel.togglePause();
      expect(viewModel.timer, const TimerIdle());

      await flip(tester, FlipDirection.left);
      viewModel.togglePause();
      expect(viewModel.timer, isA<TimerArming>());

      await elapse(tester, const Duration(minutes: 10));
      viewModel.togglePause();
      expect(viewModel.timer, isA<TimerFinished>());
    });
  });

  group('flipping away from a session', () {
    late List<Session> stopped;

    setUp(() {
      stopped = [];
      viewModel.stopped.listen(stopped.add);
    });

    testTimer('to the Clock face stops it as incomplete', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1));

      await flip(tester, FlipDirection.right);

      expect(viewModel.timer, const TimerIdle());
      expect(viewModel.ringLit.value, 0);
      expect(stopped, [Session.start(fiveMinutes, at: sessionStart)]);
    });

    testTimer('stops ticking once stopped', (tester) async {
      await startFiveMinutes(tester);
      await flip(tester, FlipDirection.right);

      await tester.pump();

      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testTimer('while paused stops it as incomplete', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 1));
      viewModel.togglePause();

      await flip(tester, FlipDirection.right);

      expect(viewModel.timer, const TimerIdle());
      expect(stopped, hasLength(1));
      expect(stopped.single.isPaused, isTrue);
    });

    testTimer('to another duration face stops it and arms that one', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      await flip(tester, FlipDirection.right);
      await flip(tester, FlipDirection.right);
      stopped.clear();
      await elapse(tester, TimerArming.duration);
      final fifteenStart = clock.now();

      await flip(tester, FlipDirection.left); // Back to the Clock face.
      await flip(tester, FlipDirection.left); // The 5-minute face.

      expect(
        viewModel.timer,
        TimerArming(face: fiveMinutes, since: clock.now()),
      );
      expect(stopped, [Session.start(fifteenMinutes, at: fifteenStart)]);
    });

    testTimer('straight to another duration face stops the first', (
      tester,
    ) async {
      await startFiveMinutes(tester);

      await flip(tester, FlipDirection.up);

      expect(stopped, [Session.start(fiveMinutes, at: sessionStart)]);
      expect(viewModel.timer, isA<TimerArming>());
      expect(viewModel.timer.face, isNot(fiveMinutes));

      await elapse(tester, TimerArming.duration);
      expect(viewModel.timer, isA<TimerRunning>());
      expect(viewModel.timer.face, isNot(fiveMinutes));
    });

    testTimer('after its end finishes it rather than stopping it', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      clock.advance(const Duration(minutes: 6));
      final states = <TimerState>[];
      viewModel.addListener(() => states.add(viewModel.timer));

      await flip(tester, FlipDirection.right);

      expect(stopped, isEmpty);
      expect(states, contains(isA<TimerFinished>()));
      expect(viewModel.timer, const TimerIdle());
    });
  });
}
