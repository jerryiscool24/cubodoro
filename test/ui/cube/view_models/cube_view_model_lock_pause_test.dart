import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'focus_lock_harness.dart';

/// A locked focus session counts down only while other apps are blocked
/// (#62): a flip that lifts the block pauses it, and flipping back goes on.
void main() {
  const away = Duration(minutes: 40);
  const left = Duration(minutes: 24);

  /// Runs a locked focus session for a minute.
  Future<void> focusForAMinute(
    WidgetTester tester,
    FocusLockHarness app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);
    await app.elapse(tester, const Duration(minutes: 1));
  }

  for (final (face, direction, back) in [
    ('the Clock face', FlipDirection.down, FlipDirection.up),
    ('a break face', FlipDirection.left, FlipDirection.right),
  ]) {
    testFocusLock('$face pauses it, for as long as it is in front', (
      tester,
      app,
    ) async {
      await focusForAMinute(tester, app);

      await app.flip(tester, direction);
      await app.elapse(tester, away);

      expect(app.viewModel.timer, isA<TimerPaused>());
      expect(app.viewModel.remaining.value, left);
      expect(app.viewModel.lockedFocus.isAway, isTrue);
      expect(app.lock.lockedUntil, isNull);
      expect(app.notifications.pending, isNull);
      expect(await app.records(tester), isEmpty);
    });

    testFocusLock('flipping back from $face goes on with the time left, '
        'locked until the new end', (tester, app) async {
      await focusForAMinute(tester, app);
      await app.flip(tester, direction);
      await app.elapse(tester, away);

      await app.flip(tester, back);

      expect(app.viewModel.timer, isA<TimerRunning>());
      expect(app.viewModel.lockedFocus.isAway, isFalse);
      expect(app.lock.lockedUntil, app.clock.now().add(left));
      await app.elapse(tester, left);
      final records = await app.records(tester);
      expect(records.single.outcome, SessionOutcome.completed);
      await tester.pumpUntilCubeRests(app.viewModel);
      await tester.pumpUntilCubeRests(app.viewModel);
    });
  }

  testFocusLock('another focus face keeps it running and locked', (
    tester,
    app,
  ) async {
    await focusForAMinute(tester, app);
    final until = app.lock.lockedUntil;

    await app.flipToAnotherFocusFace(tester);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(until, isNotNull);
    expect(app.lock.lockedUntil, until);
  });

  testFocusLock('a session the user paused stays paused on flipping back', (
    tester,
    app,
  ) async {
    await focusForAMinute(tester, app);
    app.viewModel.togglePause();

    await app.flip(tester, FlipDirection.down);
    await app.flip(tester, FlipDirection.up);

    expect(app.viewModel.timer, isA<TimerPaused>());
    expect(app.lock.lockedUntil, isNull);
  });

  testFocusLock('with Focus lock off, flipping away still stops a session', (
    tester,
    app,
  ) async {
    await app.start(tester, on: false);
    await app.startFocus(tester);

    await app.flip(tester, FlipDirection.down);

    expect(app.viewModel.timer, const TimerIdle());
  });
}
