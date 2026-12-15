import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'focus_lock_harness.dart';

/// Leaving the app while a focus face arms, as when flipping the cube and
/// locking the phone at once: the session starts on time all the same, and
/// is locked as soon as the platform allows.
void main() {
  /// When a focus session started by a flip right away ends.
  final focusEnd = DateTime(2026, 12, 12, 9, 25, 1, 500);

  void leave(FocusLockHarness app) => app.viewModel
    ..appLifecycleChanged(AppLifecycleState.inactive)
    ..appLifecycleChanged(AppLifecycleState.hidden)
    ..appLifecycleChanged(AppLifecycleState.paused);

  Future<void> comeBack(
    WidgetTester tester,
    FocusLockHarness app, {
    required Duration after,
  }) async {
    app.clock.advance(after);
    app.viewModel.appLifecycleChanged(AppLifecycleState.resumed);
    await tester.pump();
  }

  /// Flips to the 25-minute focus face, then leaves while it arms.
  Future<void> leaveArming(WidgetTester tester, FocusLockHarness app) async {
    await app.start(tester);
    await app.flip(tester, FlipDirection.up);
    expect(app.viewModel.timer, isA<TimerArming>());
    leave(app);
    await tester.pump();
  }

  group('where other apps are blocked', () {
    testFocusLock('locks as the app leaves, until the end it notifies of', (
      tester,
      app,
    ) async {
      await leaveArming(tester, app);

      expect(app.lock.lockedUntil, focusEnd);
      expect(app.notifications.pending?.endsAt, focusEnd);
    });

    testFocusLock('that lock holds the session on return, and is not asked '
        'for again', (tester, app) async {
      await leaveArming(tester, app);

      await comeBack(tester, app, after: const Duration(minutes: 10));
      expect(app.lock.locks, [focusEnd]);
      await app.flip(tester, FlipDirection.down);

      expect(app.viewModel.timer, isA<TimerRunning>());
      expect(app.viewModel.lockedFocus.isAway, isTrue);
    });

    testFocusLock('returning before the session starts unlocks until it '
        'does', (tester, app) async {
      await leaveArming(tester, app);

      await comeBack(tester, app, after: const Duration(milliseconds: 500));
      expect(app.viewModel.timer, isA<TimerArming>());
      expect(app.lock.lockedUntil, isNull);
      await app.elapse(tester, TimerArming.duration);

      expect(app.viewModel.timer, isA<TimerRunning>());
      expect(app.lock.lockedUntil, focusEnd);
    });

    testFocusLock('a lock that failed as the app left is not tried again', (
      tester,
      app,
    ) async {
      app.lock.lockFails = true;
      await leaveArming(tester, app);

      await comeBack(tester, app, after: const Duration(minutes: 10));

      expect(app.viewModel.timer, isA<TimerRunning>());
      expect(app.lock.locks, hasLength(1));
      expect(app.lock.lockedUntil, isNull);
    });

    testFocusLock('a break face that arms does not lock', (tester, app) async {
      await app.start(tester);
      await app.flip(tester, FlipDirection.left);

      leave(app);
      await tester.pump();

      expect(app.lock.locks, isEmpty);
    });
  });

  group('where the app is pinned, which only works in front', () {
    testFocusLock('locks on return for the time that remains', (
      tester,
      app,
    ) async {
      app.lock.pinsApp = true;
      await leaveArming(tester, app);
      expect(app.lock.locks, isEmpty);
      expect(app.notifications.pending?.endsAt, focusEnd);

      await comeBack(tester, app, after: const Duration(minutes: 10));

      expect(app.viewModel.timer, isA<TimerRunning>());
      expect(app.lock.lockedUntil, focusEnd);
    });

    testFocusLock('does not lock on return after the end', (tester, app) async {
      app.lock.pinsApp = true;
      await leaveArming(tester, app);

      await comeBack(tester, app, after: const Duration(hours: 1));

      expect(app.viewModel.timer, isA<TimerFinished>());
      expect(app.lock.locks, isEmpty);
    });
  });
}
