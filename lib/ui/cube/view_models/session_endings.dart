import 'dart:async';

import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/auto_cycle.dart';
import 'package:cubodoro/ui/cube/view_models/cube_faces.dart';
import 'package:cubodoro/ui/cube/view_models/cube_turner.dart';
import 'package:cubodoro/ui/cube/view_models/daily_progress.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';

/// What happens when a session ends. Owned by `CubeViewModel`, whose
/// collaborators it drives.
///
/// Every session that ends is logged through [DailyProgress]: stopped when
/// the [TimerController] stops it, completed when it runs to its end. A
/// completed focus session is logged against the plan's current task. A
/// completed session hops the cube; a completed focus session then rolls
/// it to the break face [AutoCycle] picks, once the hop is over.
class SessionEndings {
  /// Starts following [_timer].
  new({
    required this._timer,
    required this._progress,
    required this._autoCycle,
    required this._faces,
    required this._turner,
    required this._clock,
  }) {
    _timer.addListener(_onTimerChanged);
    _stoppedLogging = _timer.stopped.listen(_onStopped);
  }

  final TimerController _timer;
  final DailyProgress _progress;
  final AutoCycle _autoCycle;
  final CubeFaces _faces;
  final CubeTurner _turner;
  final Clock _clock;
  late final StreamSubscription<Session> _stoppedLogging;

  /// The last finished session seen, so each is acted on once.
  TimerFinished? _lastFinish;

  bool _disposed = false;

  /// Acts once on each session that finishes.
  void _onTimerChanged() {
    if (_timer.state case final TimerFinished finish
        when finish != _lastFinish) {
      _lastFinish = finish;
      unawaited(_onFinished(finish));
    }
  }

  /// Logs [session] as stopped when the timer stopped it.
  void _onStopped(Session session) => unawaited(
    _progress.record(
      SessionRecord.of(
        session,
        outcome: SessionOutcome.stopped,
        endedAt: _clock.now(),
      ),
    ),
  );

  /// Logs the session as completed and hops the cube while the ring bursts
  /// and refills. A focus session, which so counts as one of today's
  /// rounds, also rolls the cube with auto cycle on to the break face it
  /// picks once the hop is over.
  Future<void> _onFinished(TimerFinished finish) async {
    final session = finish.session;
    final isFocus = finish.face.kind == FaceKind.focus;
    unawaited(
      _progress.record(
        SessionRecord.of(
          session,
          outcome: SessionOutcome.completed,
          endedAt: session.endsAt,
          taskId: isFocus ? _progress.currentTask?.id : null,
        ),
      ),
    );
    FaceSlot? breakFace;
    if (isFocus) {
      breakFace = _autoCycle.breakAfterFocus(_faces.all);
    }
    await _turner.hop();
    if (_disposed || breakFace == null || _timer.state != finish) return;
    await _turner.rollTo(breakFace);
  }

  /// Stops following the timer; a finish under way stops after its hop.
  void dispose() {
    _disposed = true;
    _timer.removeListener(_onTimerChanged);
    unawaited(_stoppedLogging.cancel());
  }
}
