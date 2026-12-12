import 'dart:math' as math;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The finish (#23): a session that runs out bursts and refills the ring
/// and hops the cube for 600 ms, and only then does auto cycle roll on.
void main() {
  const frame = Duration(milliseconds: 16);
  const finish = Duration(milliseconds: 600);
  late FakeClock clock;
  late CubeViewModel viewModel;

  /// A widget test over a fresh view model, disposed at the end of [body].
  void testFinish(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      clock = FakeClock(testNow);
      final prefs = emptyPrefs();
      viewModel = CubeViewModel(
        facesRepository: FacesRepository(database: deviceDatabase(prefs)),
        haptics: FakeHaptics(),
        clock: clock,
        notifications: FakeNotifications(),
        alerts: FakeAlerts(),
        settingsRepository: SettingsRepository(database: deviceDatabase(prefs)),
        sessionRepository: SessionRepository(
          database: deviceDatabase(memoryPrefs()),
          clock: clock,
        ),
      );
      try {
        await tester.pump();
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  /// Moves the clock on by [duration] and pumps a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(frame);
  }

  /// Flips to [slot] and runs its session to the end, stopping on the
  /// frame it finishes.
  Future<void> runOut(WidgetTester tester, FaceSlot slot) async {
    for (final direction in viewModel.orientation.flipsToFront(slot)) {
      viewModel.flip(direction);
      await tester.pumpUntilCubeRests(viewModel);
    }
    final minutes = viewModel.faceIn(slot)!.minutes;
    await elapse(tester, TimerArming.duration);
    await elapse(tester, Duration(minutes: minutes));
    expect(viewModel.timer, isA<TimerFinished>());
  }

  testFinish('the finish lasts 600 ms in the standard motion', (_) async {
    expect(CubeMotion.standard.finishDuration, finish);
  });

  testFinish('auto-roll starts only after the finish animation', (
    tester,
  ) async {
    await runOut(tester, FaceSlot.third);

    // Through the whole finish, the cube stays on the focus face.
    for (var t = Duration.zero; t < finish - frame; t += frame) {
      await tester.pump(frame);
      expect(viewModel.activeFace, FaceSlot.third, reason: 'at $t');
      expect(viewModel.dragDirection, isNull, reason: 'turning at $t');
    }
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.activeFace, FaceSlot.first);
  });

  testFinish('the cube hops up and comes back down', (tester) async {
    await runOut(tester, FaceSlot.third);
    expect(viewModel.hopHeight, 0);

    await tester.pump(finish ~/ 2);
    expect(viewModel.hopHeight, greaterThan(0));
    expect(viewModel.acceptsInput, isFalse);

    await tester.pump(finish ~/ 2 + frame);
    expect(viewModel.hopHeight, 0);
  });

  testFinish('the ring bursts empty and refills over the finish', (
    tester,
  ) async {
    await runOut(tester, FaceSlot.third);
    expect(viewModel.finishProgress.value, lessThan(0.1));

    await tester.pump(finish ~/ 2);
    expect(viewModel.finishProgress.value, closeTo(0.5, 0.1));

    await tester.pump(finish ~/ 2 + frame);
    expect(viewModel.finishProgress.value, 1);
  });

  group('with Reduce Motion', () {
    testFinish('the cube does not hop, but the ring still refills', (
      tester,
    ) async {
      viewModel.motion = CubeMotion.reduced;
      await runOut(tester, FaceSlot.third);

      await tester.pump(finish ~/ 2);
      expect(viewModel.hopHeight, 0);
      expect(viewModel.finishProgress.value, closeTo(0.5, 0.1));
      expect(viewModel.activeFace, FaceSlot.third);
    });

    testFinish('the auto-roll is an eased 250 ms turn, with no squash', (
      tester,
    ) async {
      await runOut(tester, FaceSlot.third);
      // Switched mid-session, as when the setting changes in the app.
      viewModel.motion = CubeMotion.reduced;
      await tester.pump(finish + frame);

      var furthest = 0.0;
      final squashes = <({double x, double y})>{};
      void watch() {
        furthest = math.max(furthest, viewModel.dragProgress);
        squashes.add(viewModel.squashScale);
      }

      viewModel.addListener(watch);
      await tester.pump(const Duration(milliseconds: 230));
      expect(viewModel.dragDirection, isNotNull, reason: 'still turning');
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump(frame);
      viewModel.removeListener(watch);

      expect(viewModel.activeFace, FaceSlot.first);
      expect(viewModel.acceptsInput, isTrue);
      expect(furthest, lessThanOrEqualTo(1));
      expect(squashes, {(x: 1.0, y: 1.0)});
    });
  });

  testFinish('a break face hops too, and stays put', (tester) async {
    await runOut(tester, FaceSlot.first);

    await tester.pump(finish ~/ 2);
    expect(viewModel.hopHeight, greaterThan(0));

    await tester.pumpUntilCubeRests(viewModel);
    expect(viewModel.activeFace, FaceSlot.first);
    expect(viewModel.timer, isA<TimerFinished>());
  });
}
