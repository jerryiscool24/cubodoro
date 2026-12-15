import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'focus_lock_harness.dart';

/// Leaving a pinned focus session with the system's unpin gesture (#63):
/// its record is interrupted, written once, and the session runs on as a
/// plain one that is not locked again.
void main() {
  /// Runs a locked focus session for 10 minutes, then unpins.
  Future<void> unpin(WidgetTester tester, FocusLockHarness app) async {
    await app.start(tester);
    await app.startFocus(tester);
    await app.elapse(tester, const Duration(minutes: 10));
    app.lock.report(FocusLockEvent.unpinned);
    await tester.pump();
  }

  testFocusLock('logs the session as interrupted at once, while it runs on', (
    tester,
    app,
  ) async {
    await unpin(tester, app);

    expect(app.viewModel.timer, isA<TimerRunning>());
    final record = (await app.records(tester)).single;
    expect(record.outcome, SessionOutcome.interrupted);
    expect(
      record.endedAt.difference(record.startedAt),
      const Duration(minutes: 10),
    );
  });

  testFocusLock('stopping it afterwards does not log it again', (
    tester,
    app,
  ) async {
    await unpin(tester, app);

    await app.flip(tester, FlipDirection.down);

    expect(app.viewModel.timer, const TimerIdle());
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.interrupted);
  });

  testFocusLock('running out afterwards still rolls to the break, and does '
      'not log it again', (tester, app) async {
    await unpin(tester, app);

    await app.elapse(tester, const Duration(minutes: 15));
    await app.settle(tester);
    await tester.pumpUntilCubeRests(app.viewModel);
    await tester.pumpUntilCubeRests(app.viewModel);

    expect(app.viewModel.timer.face!.minutes, 5);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.interrupted);
    expect(app.viewModel.today.roundsToday, 0);
  });

  testFocusLock('a session run out after an escape is no round towards the '
      'long break', (tester, app) async {
    await unpin(tester, app);
    await app.finishFocus(tester);
    expect(app.viewModel.timer.face?.minutes, 5);

    for (final breakMinutes in [5, 5, 5, 15]) {
      await app.flipTo(tester, FaceSlot.third);
      await app.elapse(tester, TimerArming.duration);
      await app.finishFocus(tester);
      expect(app.viewModel.timer.face?.minutes, breakMinutes);
    }
  });

  testFocusLock('with another face in front, ends it as interrupted', (
    tester,
    app,
  ) async {
    await app.start(tester);
    await app.startFocus(tester);
    await app.flip(tester, FlipDirection.down);

    app.lock.report(FocusLockEvent.unpinned);
    await tester.pump();

    expect(app.viewModel.timer, const TimerIdle());
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.interrupted);
  });

  testFocusLock('pausing and resuming it does not lock it again', (
    tester,
    app,
  ) async {
    await unpin(tester, app);

    app.viewModel
      ..togglePause()
      ..togglePause();
    await tester.pump();

    expect(app.viewModel.timer, isA<TimerRunning>());
    expect(app.lock.locks, hasLength(1));
  });

  testFocusLock('turning Focus lock off and on locks it again, and a second '
      'unpin logs nothing more', (tester, app) async {
    await unpin(tester, app);
    final setting = app.viewModel.lockedFocus.setting;

    await tester.runAsync<void>(() async {
      await setting.turnOff();
      await setting.turnOn();
    });
    await tester.pump();
    expect(app.lock.locks, hasLength(2));
    app.lock.report(FocusLockEvent.unpinned);

    expect(await app.records(tester), hasLength(1));
  });

  testFocusLock('the next session locks, and completes, as usual', (
    tester,
    app,
  ) async {
    await unpin(tester, app);
    await app.flip(tester, FlipDirection.down);

    await app.startFocus(tester);
    expect(app.lock.lockedUntil, isNotNull);
    await app.elapse(tester, const Duration(minutes: 25));

    final records = await app.records(tester);
    expect(
      [for (final record in records) record.outcome],
      [SessionOutcome.interrupted, SessionOutcome.completed],
    );
  });
}
