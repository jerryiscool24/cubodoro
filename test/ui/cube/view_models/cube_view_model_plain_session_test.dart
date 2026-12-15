import 'dart:async';

import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'focus_lock_harness.dart';

/// When a focus session with Focus lock on is a plain one (#62, #63): its
/// lock failed, was declined or went, so a flip stops it.
void main() {
  testFocusLock('a lock that failed leaves a plain session that a flip '
      'stops', (tester, app) async {
    app.lock.lockFails = true;
    await app.leaveFocus(tester);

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
    await app.leaveFocus(tester);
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

  testFocusLock('a lock asked for again and not confirmed does not hold the '
      'session: the next focus face landed on arms', (tester, app) async {
    await app.leaveFocus(tester);
    // As on Android, where a decline looks like a prompt still on screen.
    app.lock.lockDialog = Completer();
    await app.flip(tester, FlipDirection.up);
    final other = await app.flipToAnotherFocusFace(tester);

    expect(app.viewModel.activeFace, other.slot);
    expect(app.viewModel.lockedFocus.isAway, isFalse);
    expect(app.viewModel.timer, isA<TimerArming>());
    expect(app.viewModel.timer.face, other);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.stopped);
  });

  testFocusLock('a lock confirmed again holds the session again', (
    tester,
    app,
  ) async {
    await app.leaveFocus(tester);
    final dialog = app.lock.lockDialog = Completer();
    await app.flip(tester, FlipDirection.up);

    dialog.complete();
    await tester.pump();
    await app.flip(tester, FlipDirection.down);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.viewModel.lockedFocus.isAway, isTrue);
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
    await app.leaveFocus(tester);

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
}
