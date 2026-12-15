import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'focus_lock_harness.dart';

/// A locked focus session (#62) that runs out at the moment a face lands,
/// before the timer has noticed.
void main() {
  testFocusLock('a session that runs out as the Clock face lands is '
      'completed, not paused', (tester, app) async {
    await app.start(tester);
    await app.startFocus(tester);
    await tester.pump();

    // The turner notifies with the new face in front just before it lands.
    var ranOut = false;
    app.viewModel.addListener(() {
      if (ranOut || app.viewModel.activeFace != FaceSlot.clock) return;
      ranOut = true;
      expectSync(app.viewModel.timer, isA<TimerRunning>());
      app.clock.advance(const Duration(minutes: 25));
    });
    await app.flip(tester, FlipDirection.down);

    expect(ranOut, isTrue);
    expect(app.viewModel.timer, const TimerIdle());
    expect(app.lock.lockedUntil, isNull);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.completed);
  });
}
