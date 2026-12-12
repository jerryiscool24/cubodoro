import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

/// The cube view model across app lifecycle changes (#17): in the
/// background nothing ticks, and on resume the timer is recomputed from the
/// [FakeClock], however far it jumped.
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

  /// A widget test that disposes the view model at the end of [body].
  void testLifecycle(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  /// Moves the clock on by [duration] and pumps a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Arms the 5-minute face and lets the arm complete.
  Future<void> startFiveMinutes(WidgetTester tester) async {
    viewModel.flip(FlipDirection.left);
    await tester.pumpUntilCubeRests(viewModel);
    await elapse(tester, TimerArming.duration);
  }

  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    testLifecycle('stops repainting a running session when $state', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      await elapse(tester, const Duration(seconds: 10));
      final lit = viewModel.ringLit.value;
      final shown = viewModel.remaining.value;

      viewModel.appLifecycleChanged(state);
      await elapse(tester, const Duration(seconds: 30));

      expect(viewModel.ringLit.value, lit);
      expect(viewModel.remaining.value, shown);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  }

  group('on resume', () {
    testLifecycle('shows the time left by the Clock and ticks again', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      viewModel.appLifecycleChanged(AppLifecycleState.paused);
      clock.advance(const Duration(minutes: 2, seconds: 30));

      viewModel.appLifecycleChanged(AppLifecycleState.resumed);

      expect(
        viewModel.remaining.value,
        const Duration(minutes: 2, seconds: 30),
      );
      expect(viewModel.ringLit.value, closeTo(0.5, 0.001));

      await elapse(tester, const Duration(seconds: 30));
      expect(viewModel.remaining.value, const Duration(minutes: 2));
    });

    for (final away in [
      const Duration(milliseconds: 1),
      const Duration(seconds: 59, milliseconds: 400),
      const Duration(minutes: 4, seconds: 59),
    ]) {
      testLifecycle('is within a second of the Clock after $away away', (
        tester,
      ) async {
        await startFiveMinutes(tester);
        viewModel.appLifecycleChanged(AppLifecycleState.paused);
        clock.advance(away);

        viewModel.appLifecycleChanged(AppLifecycleState.resumed);

        final left = const Duration(minutes: 5) - away;
        expect(
          (viewModel.remaining.value - left).abs(),
          lessThanOrEqualTo(const Duration(seconds: 1)),
        );
      });
    }

    testLifecycle('finishes a session whose end passed while away', (
      tester,
    ) async {
      await startFiveMinutes(tester);
      final session = (viewModel.timer as TimerRunning).session;
      viewModel.appLifecycleChanged(AppLifecycleState.paused);
      clock.advance(const Duration(hours: 3));

      viewModel.appLifecycleChanged(AppLifecycleState.resumed);

      expect(viewModel.timer, TimerFinished(session));
      expect(viewModel.remaining.value, Duration.zero);
      // Once the finish's hop is over, nothing ticks.
      await tester.pumpUntilCubeRests(viewModel);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testLifecycle('runs a session whose arm completed while away', (
      tester,
    ) async {
      viewModel.flip(FlipDirection.left);
      await tester.pumpUntilCubeRests(viewModel);
      viewModel.appLifecycleChanged(AppLifecycleState.inactive);
      clock.advance(TimerArming.duration + const Duration(minutes: 1));

      viewModel.appLifecycleChanged(AppLifecycleState.resumed);

      expect(viewModel.timer, isA<TimerRunning>());
      expect(viewModel.timer.face, fiveMinutes);
      expect(viewModel.remaining.value, const Duration(minutes: 4));
    });

    testLifecycle('leaves the idle cube without a ticker', (tester) async {
      viewModel
        ..appLifecycleChanged(AppLifecycleState.paused)
        ..appLifecycleChanged(AppLifecycleState.resumed);

      expect(viewModel.timer, const TimerIdle());
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  testLifecycle('a cold start begins idle, whatever was running', (
    tester,
  ) async {
    final prefs = emptyPrefs();
    final before = CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(prefs)),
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
    try {
      before.flip(FlipDirection.left);
      await tester.pumpUntilCubeRests(before);
      await elapse(tester, TimerArming.duration);
      expect(before.timer, isA<TimerRunning>());
      before.appLifecycleChanged(AppLifecycleState.paused);
    } finally {
      before.dispose();
    }

    final after = CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(prefs)),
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
    try {
      await tester.pump();
      expect(after.timer, const TimerIdle());
      expect(after.remaining.value, Duration.zero);
      verifyNever(() => prefs.setString(any(), any()));
      verifyNever(() => prefs.setInt(any(), any()));
      verifyNever(() => prefs.setStringList(any(), any()));
    } finally {
      after.dispose();
    }
  });
}
