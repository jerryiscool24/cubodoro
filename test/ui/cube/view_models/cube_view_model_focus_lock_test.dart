import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'focus_lock_harness.dart';

/// Focus lock (#62): with it on, other apps are blocked while a focus face
/// runs, and only then.
void main() {
  /// When a focus session started by `startFocus` right away ends.
  final focusEnd = DateTime(2026, 12, 12, 9, 25, 1, 500);

  testFocusLock('off, a focus session never touches the lock', (
    tester,
    app,
  ) async {
    await app.start(tester, on: false);
    await app.startFocus(tester);
    await app.flip(tester, FlipDirection.down);

    expect(app.lock.wasUsed, isFalse);
  });

  testFocusLock('on an unsupported device never touches the lock', (
    tester,
    app,
  ) async {
    app.lock.supported = false;
    await app.start(tester);
    await app.startFocus(tester);

    expect(app.lock.wasUsed, isFalse);
  });

  testFocusLock('locks until the session ends once it runs, not while it '
      'arms', (tester, app) async {
    await app.start(tester);
    await app.flip(tester, FlipDirection.up);
    expect(app.viewModel.timer, isA<TimerArming>());
    expect(app.lock.locks, isEmpty);

    await app.elapse(tester, TimerArming.duration);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.lock.locks, [focusEnd]);
  });

  testFocusLock('a break does not lock', (tester, app) async {
    await app.start(tester);
    await app.flip(tester, FlipDirection.left);
    await app.elapse(tester, TimerArming.duration);

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.lock.locks, isEmpty);
  });

  testFocusLock('unlocks when the session finishes', (tester, app) async {
    await app.start(tester);
    await app.startFocus(tester);

    await app.elapse(tester, const Duration(minutes: 25));

    expect(app.viewModel.timer, isA<TimerFinished>());
    expect(app.lock.lockedUntil, isNull);
  });

  for (final (face, direction) in [
    ('the Clock face', FlipDirection.down),
    ('a break face', FlipDirection.left),
  ]) {
    testFocusLock('unlocks as $face lands', (tester, app) async {
      await app.start(tester);
      await app.startFocus(tester);
      expect(app.lock.lockedUntil, focusEnd);

      await app.flip(tester, direction);

      expect(app.lock.lockedUntil, isNull);
    });
  }

  testFocusLock('pausing unlocks, and resuming locks until the new end', (
    tester,
    app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);

    app.viewModel.togglePause();
    await app.elapse(tester, const Duration(minutes: 10));
    expect(app.lock.lockedUntil, isNull);

    app.viewModel.togglePause();
    await tester.pump();
    expect(app.lock.lockedUntil, focusEnd.add(const Duration(minutes: 10)));
  });

  testFocusLock('a relaunch clears the lock a killed session left', (
    tester,
    app,
  ) async {
    app.lock.lockedUntil = focusEnd;

    await app.start(tester);

    expect(app.lock.lockedUntil, isNull);
  });

  testFocusLock('a confirmation answered after leaving the session does not '
      'leave it locked', (tester, app) async {
    final dialog = app.lock.lockDialog = Completer();
    await app.start(tester);
    await app.startFocus(tester);
    await app.flip(tester, FlipDirection.down);

    dialog.complete();
    await tester.pump();

    expect(app.lock.lockedUntil, isNull);
  });

  testFocusLock('an unlock that failed is tried again when the app resumes', (
    tester,
    app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);
    app.lock.unlockFails = true;
    await app.flip(tester, FlipDirection.down);
    expect(app.lock.lockedUntil, focusEnd);

    app.lock.unlockFails = false;
    app.viewModel
      ..appLifecycleChanged(AppLifecycleState.paused)
      ..appLifecycleChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(app.lock.lockedUntil, isNull);
  });

  testFocusLock('a session that ran out in the background unlocks on resume', (
    tester,
    app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);
    app.viewModel.appLifecycleChanged(AppLifecycleState.paused);
    app.clock.advance(const Duration(hours: 1));

    app.viewModel.appLifecycleChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(app.lock.lockedUntil, isNull);
  });
}
