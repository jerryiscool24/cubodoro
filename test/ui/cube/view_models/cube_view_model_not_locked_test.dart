import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/session_lock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'focus_lock_harness.dart';

/// Saying that a focus session isn't locked though Focus lock is on
/// (`LockedFocus.isNotLocked`): its lock failed or was never confirmed. A
/// lock lifted on purpose is not one that failed.
void main() {
  Future<void> startFocus(WidgetTester tester, FocusLockHarness app) async {
    await app.start(tester);
    await app.startFocus(tester);
    await tester.pump();
  }

  testFocusLock('a session that locked is not said to be unlocked', (
    tester,
    app,
  ) async {
    await startFocus(tester, app);
    await app.elapse(tester, SessionLock.confirmGrace);

    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);
  });

  testFocusLock('a lock that failed is said until the session ends, which '
      'runs on', (tester, app) async {
    app.lock.lockFails = true;
    await startFocus(tester, app);

    expect(app.viewModel.lockedFocus.isNotLocked, isTrue);
    expect(app.viewModel.timer, isA<TimerRunning>());

    await app.elapse(tester, const Duration(minutes: 25));
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);
  });

  testFocusLock('a lock nobody confirms is said after a while, until it is '
      'confirmed', (tester, app) async {
    // As on Android, where a decline looks like a prompt still on screen.
    final dialog = app.lock.lockDialog = Completer();
    await startFocus(tester, app);
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);

    await app.elapse(tester, SessionLock.confirmGrace);
    expect(app.viewModel.lockedFocus.isNotLocked, isTrue);

    dialog.complete();
    await tester.pump();
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);
    expect(app.lock.lockedUntil, isNotNull);
  });

  testFocusLock('a lock that failed as the app was left is said on '
      'return', (tester, app) async {
    app.lock.lockFails = true;
    await app.start(tester);
    await app.flip(tester, FlipDirection.up);
    app.viewModel.appLifecycleChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);

    app.clock.advance(const Duration(minutes: 5));
    app.viewModel.appLifecycleChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(app.viewModel.lockedFocus.isNotLocked, isTrue);
  });

  testFocusLock('nothing is said while paused or with Focus lock turned '
      'off', (tester, app) async {
    app.lock.lockFails = true;
    await startFocus(tester, app);

    app.viewModel.togglePause();
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);
    app.viewModel.togglePause();
    expect(app.viewModel.lockedFocus.isNotLocked, isTrue);

    await tester.runAsync<void>(app.viewModel.lockedFocus.setting.turnOff);
    await tester.pump();
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);
  });

  testFocusLock("nothing is said after the user's own unpin", (
    tester,
    app,
  ) async {
    await startFocus(tester, app);

    app.lock.report(FocusLockEvent.unpinned);
    await app.elapse(tester, SessionLock.confirmGrace);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);
  });

  testFocusLock('a lock replaced before it was confirmed leaves it to the '
      'new one', (tester, app) async {
    final first = app.lock.lockDialog = Completer();
    await startFocus(tester, app);
    final second = app.lock.lockDialog = Completer();
    app.viewModel
      ..togglePause()
      ..togglePause();
    expect(app.lock.locks, hasLength(2));

    // The platform fails the old one, as it is no longer wanted.
    app.lock.lockFails = true;
    first.complete();
    await tester.pump();
    expect(app.viewModel.lockedFocus.isNotLocked, isFalse);

    app.lock.lockFails = false;
    second.complete();
    await tester.pump();
    expect(app.lock.lockedUntil, isNotNull);
  });
}
