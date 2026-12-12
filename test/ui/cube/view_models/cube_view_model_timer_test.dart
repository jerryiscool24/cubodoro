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

  testTimer('is idle on the Clock face', (tester) async {
    expect(viewModel.timer, const TimerIdle());
    expect(viewModel.ringLit.value, 0);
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

    testTimer('stops ticking once finished and its hop is over', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 5));

      await tester.pumpUntilCubeRests(viewModel);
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
    await tester.pumpUntilCubeRests(viewModel);

    await flip(tester, FlipDirection.right); // Clock face.
    expect(viewModel.timer, const TimerIdle());
    await flip(tester, FlipDirection.left);

    expect(viewModel.timer, TimerArming(face: fiveMinutes, since: finishedAt));
  });
}
