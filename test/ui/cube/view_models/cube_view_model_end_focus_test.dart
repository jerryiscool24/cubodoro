import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'focus_lock_harness.dart';

/// Ending a locked focus session early (#62): a flip away no longer stops
/// it; a 3-second hold on the Clock face does.
void main() {
  const almost = Duration(milliseconds: 2900);
  const rest = Duration(milliseconds: 100);

  /// Runs a locked focus session, then flips to the Clock face.
  Future<void> leaveFocus(WidgetTester tester, FocusLockHarness app) async {
    await app.start(tester);
    await app.startFocus(tester);
    await app.flip(tester, FlipDirection.down);
  }

  testFocusLock('a flip to the Clock face leaves the session running', (
    tester,
    app,
  ) async {
    await leaveFocus(tester, app);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.viewModel.lockedFocus.isAway, isTrue);
    expect(app.viewModel.lockedFocus.canEnd, isTrue);
    expect(await app.records(tester), isEmpty);
  });

  testFocusLock('a 3-second hold ends it as stopped', (tester, app) async {
    await leaveFocus(tester, app);

    app.viewModel.lockedFocus.holdStart();
    await app.elapse(tester, almost);
    expect(app.viewModel.timer, isA<TimerRunning>());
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
    await leaveFocus(tester, app);

    for (var i = 0; i < 2; i++) {
      app.viewModel.lockedFocus.holdStart();
      await app.elapse(tester, almost);
      app.viewModel.lockedFocus.holdCancel();
      await app.elapse(tester, const Duration(seconds: 1));
    }

    expect(app.viewModel.timer, isA<TimerRunning>());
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
      await leaveFocus(tester, app);
      app.viewModel.lockedFocus.holdStart();
      await app.elapse(tester, const Duration(seconds: 2));

      interrupt(app);
      await app.elapse(tester, const Duration(seconds: 2));

      expect(app.viewModel.lockedFocus.holdProgress.value, 0);
      expect(app.viewModel.timer, isA<TimerRunning>());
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
    await leaveFocus(tester, app);
    final end = app.lock.locks.single;

    await app.flip(tester, FlipDirection.up);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.viewModel.lockedFocus.isAway, isFalse);
    expect(app.lock.lockedUntil, end);
    expect(await app.records(tester), isEmpty);
  });

  testFocusLock('a break face neither stops it nor starts a break', (
    tester,
    app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);
    final focus = app.viewModel.timer;

    await app.flip(tester, FlipDirection.left);
    await app.elapse(tester, const Duration(seconds: 5));

    expect(app.viewModel.timer, focus);
    expect(app.viewModel.lockedFocus.isAway, isTrue);
    expect(app.viewModel.lockedFocus.canEnd, isFalse);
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

  testFocusLock('a tap on the Clock face does not pause it', (
    tester,
    app,
  ) async {
    await leaveFocus(tester, app);

    app.viewModel.togglePause();

    expect(app.viewModel.timer, isA<TimerRunning>());
  });

  testFocusLock('it still finishes on time, and rolls to a break that '
      'starts', (tester, app) async {
    await leaveFocus(tester, app);

    await app.elapse(tester, const Duration(minutes: 25));
    await app.settle(tester);
    await tester.pumpUntilCubeRests(app.viewModel);
    await tester.pumpUntilCubeRests(app.viewModel);

    expect(app.viewModel.timer, isA<TimerArming>());
    expect(app.viewModel.timer.face!.minutes, 5);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.completed);
  });

  testFocusLock('finishing with the break face already in front starts that '
      'break', (tester, app) async {
    await app.start(tester);
    await app.startFocus(tester);
    await app.flip(tester, FlipDirection.left);
    expect(app.viewModel.faceIn(app.viewModel.activeFace)!.minutes, 5);

    await app.elapse(tester, const Duration(minutes: 25));
    await app.settle(tester);
    await tester.pumpUntilCubeRests(app.viewModel);
    await tester.pump();

    expect(app.viewModel.timer, isA<TimerArming>());
    expect(app.viewModel.timer.face!.minutes, 5);
  });

  testFocusLock('a lock that failed leaves a plain session that a flip '
      'stops', (tester, app) async {
    app.lock.lockFails = true;
    await leaveFocus(tester, app);

    expect(app.viewModel.timer, const TimerIdle());
    expect(app.viewModel.lockedFocus.isAway, isFalse);
  });

  testFocusLock('a declined lock is not an escape, and is not asked for again '
      'on resume', (tester, app) async {
    app.lock.lockFails = true;
    await app.start(tester);
    await app.startFocus(tester);

    app.viewModel
      ..togglePause()
      ..togglePause();
    await tester.pump();
    expect(app.lock.locks, hasLength(1));
    await app.flip(tester, FlipDirection.down);

    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.stopped);
  });

  testFocusLock('a decline that only answers once the session is paused is '
      'not asked for again either', (tester, app) async {
    app.lock
      ..lockFails = true
      ..lockDialog = Completer();
    await app.start(tester);
    await app.startFocus(tester);

    app.viewModel.togglePause();
    app.lock.lockDialog!.complete();
    await tester.pump();
    app.viewModel.togglePause();
    await tester.pump();

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.lock.locks, hasLength(1));
  });

  testFocusLock('a locked session whose next lock is declined is a plain one, '
      'so the flip away that shows it ends it', (tester, app) async {
    await leaveFocus(tester, app);
    app.lock
      ..lockFails = true
      ..lockDialog = Completer();
    await app.flip(tester, FlipDirection.up);

    await app.flip(tester, FlipDirection.down);
    app.lock.lockDialog!.complete();
    await tester.pump();

    expect(app.viewModel.timer, const TimerIdle());
    expect(app.viewModel.lockedFocus.isAway, isFalse);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.stopped);
  });

  testFocusLock('an unpinned session is a plain session that a flip stops', (
    tester,
    app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);

    app.lock.report(FocusLockEvent.unpinned);
    await tester.pump();
    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.viewModel.lockedFocus.setting.isOn, isTrue);
    await app.flip(tester, FlipDirection.down);

    expect(app.viewModel.timer, const TimerIdle());
  });

  testFocusLock('turning Focus lock off on the Clock face ends the session', (
    tester,
    app,
  ) async {
    await leaveFocus(tester, app);

    await tester.runAsync<void>(app.viewModel.lockedFocus.setting.turnOff);
    await tester.pump();

    expect(app.viewModel.timer, const TimerIdle());
    expect(app.lock.lockedUntil, isNull);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.stopped);
  });

  testFocusLock('a revoked permission unlocks, and the session on its own '
      'face goes on', (tester, app) async {
    await app.start(tester);
    await app.startFocus(tester);

    app.lock.report(FocusLockEvent.permissionRevoked);
    await app.settle(tester);

    expect(app.viewModel.lockedFocus.setting.isOn, isFalse);
    expect(app.lock.lockedUntil, isNull);
    expect(app.viewModel.timer, isA<TimerRunning>());
    await app.flip(tester, FlipDirection.down);
    expect(app.viewModel.timer, const TimerIdle());
  });

  testFocusLock('replaced data unlocks and drops the session unlogged', (
    tester,
    app,
  ) async {
    await leaveFocus(tester, app);

    app.dataReplaced.add(null);
    await app.settle(tester);

    expect(app.viewModel.timer, const TimerIdle());
    expect(app.lock.lockedUntil, isNull);
    expect(await app.records(tester), isEmpty);
  });
}
