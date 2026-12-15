import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'focus_lock_harness.dart';

/// Ending a locked focus session early (#62): a flip away no longer stops
/// it, only pauses it as the block lifts (`cube_view_model_lock_pause_test`);
/// a 3-second hold on the Clock face does.
void main() {
  const almost = Duration(milliseconds: 2900);
  const rest = Duration(milliseconds: 100);

  testFocusLock(
    'a flip to the Clock face leaves the session on, to be ended there',
    (tester, app) async {
      await app.leaveFocus(tester);

      expect(app.viewModel.timer, isA<TimerPaused>());
      expect(app.viewModel.lockedFocus.isAway, isTrue);
      expect(app.viewModel.lockedFocus.canEnd, isTrue);
      expect(await app.records(tester), isEmpty);
    },
  );

  testFocusLock('a 3-second hold ends it as stopped', (tester, app) async {
    await app.leaveFocus(tester);

    app.viewModel.lockedFocus.holdStart();
    await app.elapse(tester, almost);
    expect(app.viewModel.timer, isA<TimerPaused>());
    expect(app.viewModel.lockedFocus.holdProgress.value, closeTo(0.967, 0.001));
    await app.elapse(tester, rest);

    expect(app.viewModel.timer, const TimerIdle());
    expect(app.viewModel.lockedFocus.isAway, isFalse);
    expect(app.viewModel.lockedFocus.holdProgress.value, 0);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.stopped);
  });

  testFocusLock('a shorter hold does not, and the next starts over', (
    tester,
    app,
  ) async {
    await app.leaveFocus(tester);

    for (var i = 0; i < 2; i++) {
      app.viewModel.lockedFocus.holdStart();
      await app.elapse(tester, almost);
      app.viewModel.lockedFocus.holdCancel();
      await app.elapse(tester, const Duration(seconds: 1));
    }

    expect(app.viewModel.timer, isA<TimerPaused>());
    expect(app.viewModel.lockedFocus.holdProgress.value, 0);
  });

  for (final (what, interrupt) in [
    (
      'a flip',
      (FocusLockHarness app) => app.viewModel.flip(FlipDirection.left),
    ),
    ('a drag', (FocusLockHarness app) => app.viewModel.dragStart(cubeSize: 9)),
    (
      'leaving the app',
      (FocusLockHarness app) =>
          app.viewModel.appLifecycleChanged(AppLifecycleState.inactive),
    ),
  ]) {
    testFocusLock('$what gives the hold up', (tester, app) async {
      await app.leaveFocus(tester);
      app.viewModel.lockedFocus.holdStart();
      await app.elapse(tester, const Duration(seconds: 2));

      interrupt(app);
      await app.elapse(tester, const Duration(seconds: 2));

      expect(app.viewModel.lockedFocus.holdProgress.value, 0);
      expect(app.viewModel.timer, isA<TimerPaused>());
      app.viewModel.dragCancel();
      await tester.pumpUntilCubeRests(app.viewModel);
    });
  }

  testFocusLock('a hold does nothing with no locked session to end', (
    tester,
    app,
  ) async {
    await app.start(tester);

    app.viewModel.lockedFocus.holdStart();
    await app.elapse(tester, const Duration(seconds: 4));

    expect(app.viewModel.lockedFocus.holdProgress.value, 0);
    expect(app.viewModel.timer, const TimerIdle());
  });

  testFocusLock('flipping back locks the same session again', (
    tester,
    app,
  ) async {
    await app.leaveFocus(tester);
    final end = app.lock.locks.single;

    await app.flip(tester, FlipDirection.up);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.viewModel.lockedFocus.isAway, isFalse);
    expect(app.lock.lockedUntil, end);
    expect(await app.records(tester), isEmpty);
  });

  testFocusLock('a paused locked session still takes a hold to end', (
    tester,
    app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);
    app.viewModel.togglePause();
    await app.flip(tester, FlipDirection.down);
    expect(app.viewModel.timer, isA<TimerPaused>());

    app.viewModel.lockedFocus.holdStart();
    await app.elapse(tester, const Duration(seconds: 3));

    expect(app.viewModel.timer, const TimerIdle());
  });

  testFocusLock('a tap on the Clock face does not resume it', (
    tester,
    app,
  ) async {
    await app.leaveFocus(tester);

    app.viewModel.togglePause();

    expect(app.viewModel.timer, isA<TimerPaused>());
  });

  testFocusLock('behind another focus face it still finishes on time, and '
      'rolls to a break that starts', (tester, app) async {
    await app.start(tester);
    await app.startFocus(tester);
    await app.flipToAnotherFocusFace(tester);

    await app.finishFocus(tester);

    expect(app.viewModel.timer, isA<TimerArming>());
    expect(app.viewModel.timer.face?.minutes, 5);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.completed);
  });

  testFocusLock('replaced data unlocks and drops the session unlogged', (
    tester,
    app,
  ) async {
    await app.leaveFocus(tester);

    app.dataReplaced.add(null);
    await app.settle(tester);

    expect(app.viewModel.timer, const TimerIdle());
    expect(app.lock.lockedUntil, isNull);
    expect(await app.records(tester), isEmpty);
  });
}
