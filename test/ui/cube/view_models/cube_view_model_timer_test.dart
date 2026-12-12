import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The timer side of the cube view model (#15): landing arms a face, the
/// arm starts a session, and the session runs to its end.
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
      facesRepository: FacesRepository(prefs: emptyPrefs()),
      haptics: FakeHaptics(),
      clock: clock,
      notifications: FakeNotifications(),
      alerts: FakeAlerts(),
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

  testTimer('is idle on the Clock face', (tester) async {
    expect(viewModel.timer, const TimerIdle());
    expect(viewModel.ringLit.value, 0);
  });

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

  group('a running session', () {
    testTimer('counts down the digits a second at a time', (tester) async {
      await startFiveMinutes(tester);
      expect(viewModel.remaining.value, const Duration(minutes: 5));

      await elapse(tester, const Duration(milliseconds: 400));
      expect(viewModel.remaining.value, const Duration(minutes: 5));

      await elapse(tester, const Duration(milliseconds: 600));
      expect(
        viewModel.remaining.value,
        const Duration(minutes: 4, seconds: 59),
      );

      await elapse(tester, const Duration(minutes: 2, seconds: 29));
      expect(
        viewModel.remaining.value,
        const Duration(minutes: 2, seconds: 30),
      );
    });

    testTimer('changes the digits only when the second changes', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      var changes = 0;
      viewModel.remaining.addListener(() => changes++);

      // 63 frames of 16 ms: just over one second.
      for (var i = 0; i < 63; i++) {
        await elapse(tester, const Duration(milliseconds: 16));
      }

      expect(changes, 1);
    });

    testTimer('drains the ring smoothly, every frame', (tester) async {
      await startFiveMinutes(tester);
      expect(viewModel.ringLit.value, 1);

      await elapse(tester, const Duration(minutes: 1, seconds: 15));
      expect(viewModel.ringLit.value, 0.75);

      final before = viewModel.ringLit.value;
      await elapse(tester, const Duration(milliseconds: 16));
      expect(viewModel.ringLit.value, lessThan(before));
    });

    testTimer('does not notify listeners as it counts down', (tester) async {
      await startFiveMinutes(tester);
      var notified = 0;
      viewModel.addListener(() => notified++);

      await elapse(tester, const Duration(minutes: 1));
      await elapse(tester, const Duration(minutes: 1));

      expect(notified, 0);
    });

    testTimer('takes its time from the clock, not from frames', (tester) async {
      await startFiveMinutes(tester);

      // Many frames, but the clock has not moved.
      await tester.pump(const Duration(minutes: 3));

      expect(viewModel.remaining.value, const Duration(minutes: 5));
    });

    testTimer('finishes at its end', (tester) async {
      await startFiveMinutes(tester);

      await elapse(tester, const Duration(minutes: 4, seconds: 59));
      expect(viewModel.timer, isA<TimerRunning>());
      expect(viewModel.remaining.value, const Duration(seconds: 1));

      await elapse(tester, const Duration(seconds: 1));
      expect(
        viewModel.timer,
        TimerFinished(Session.start(fiveMinutes, at: sessionStart)),
      );
      expect(viewModel.remaining.value, Duration.zero);
      expect(viewModel.ringLit.value, 0);
    });

    testTimer('stops ticking once finished', (tester) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 5));

      await tester.pump();

      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testTimer('finishes straight away if the clock jumps past its end', (
      tester,
    ) async {
      await startFiveMinutes(tester);

      await elapse(tester, const Duration(hours: 2));

      expect(viewModel.timer, isA<TimerFinished>());
    });
  });

  testTimer('an idle cube does not tick', (tester) async {
    await tester.pump();

    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testTimer('a finished face arms again when the cube lands on it', (
    tester,
  ) async {
    await startFiveMinutes(tester);
    await elapse(tester, const Duration(minutes: 5));
    final finishedAt = clock.now();

    await flip(tester, FlipDirection.right); // Clock face.
    expect(viewModel.timer, const TimerIdle());
    await flip(tester, FlipDirection.left);

    expect(viewModel.timer, TimerArming(face: fiveMinutes, since: finishedAt));
  });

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
