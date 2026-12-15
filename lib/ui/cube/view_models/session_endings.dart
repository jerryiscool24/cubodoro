import 'dart:async';

import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/check_in.dart';
import 'package:cubodoro/domain/models/check_in_answer.dart';
import 'package:cubodoro/domain/models/check_in_kind.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/check_in/view_models/check_in_view_model.dart';
import 'package:cubodoro/ui/cube/view_models/auto_cycle.dart';
import 'package:cubodoro/ui/cube/view_models/cube_faces.dart';
import 'package:cubodoro/ui/cube/view_models/cube_turner.dart';
import 'package:cubodoro/ui/cube/view_models/daily_progress.dart';
import 'package:cubodoro/ui/cube/view_models/locked_focus.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';

/// What happens when a session ends. Owned by `CubeViewModel`, whose
/// collaborators it drives.
///
/// Every session that ends is logged through [DailyProgress]: stopped when
/// the [TimerController] stops it, completed when it runs to its end, and
/// interrupted as soon as the user escapes its Focus lock
/// ([LockedFocus.escaped]). An escaped session may run on, and then ends
/// like any other except that it is not logged again and is no round
/// towards the long break. A completed focus session is logged against the
/// plan's current task. A completed session hops the cube; a completed
/// focus session then rolls it to the break face [AutoCycle] picks, once
/// the hop is over.
///
/// A completed focus session with a current task first asks the
/// [CheckInViewModel] `Done with [task]?`, once its record is written, and
/// holds the roll until it is answered or times out. Done marks the task
/// done through the [TaskRepository], so the plan's next open task becomes
/// current. A completed break with a current task asks `Back to [task]?`,
/// with no roll to hold; Switch task moves the next open task first in the
/// order, wrapping to the first.
///
/// Done on the plan's last open task finishes the plan: [planFinished]
/// fires once the cube has rolled to the break (or, with no roll, once the
/// hop is over), unless a new session started meanwhile.
class SessionEndings {
  /// Starts following [_timer].
  new({
    required LockedFocus lockedFocus,
    required this._timer,
    required this._progress,
    required this._autoCycle,
    required this._faces,
    required this._turner,
    required this._clock,
    required this._checkIn,
    this._tasks,
  }) {
    _timer.addListener(_onTimerChanged);
    _stoppedLogging = _timer.stopped.listen(_onStopped);
    _escapedLogging = lockedFocus.escaped.listen(_onEscaped);
  }

  final TimerController _timer;
  final DailyProgress _progress;
  final AutoCycle _autoCycle;
  final CubeFaces _faces;
  final CubeTurner _turner;
  final Clock _clock;
  final CheckInViewModel _checkIn;
  final TaskRepository? _tasks;
  late final StreamSubscription<Session> _stoppedLogging;
  late final StreamSubscription<Session> _escapedLogging;
  final _planFinished = StreamController<void>.broadcast();

  /// Fires each time the check-in marks the plan's last open task done,
  /// once the cube has settled after the finish.
  Stream<void> get planFinished => _planFinished.stream;

  /// The last finished session seen, so each is acted on once.
  TimerFinished? _lastFinish;

  /// When the last session the user escaped started: its record is
  /// written already.
  DateTime? _escapedSince;

  bool _disposed = false;

  /// Acts once on each session that finishes. A new session starting
  /// answers any pending check-in [CheckInAnswer.stay], so the current
  /// task never changes under it.
  void _onTimerChanged() {
    switch (_timer.state) {
      case final TimerFinished finish when finish != _lastFinish:
        _lastFinish = finish;
        unawaited(_onFinished(finish));
      case TimerArming() || TimerRunning():
        _checkIn.answer(CheckInAnswer.stay);
      case TimerIdle() || TimerPaused() || TimerFinished():
        break;
    }
  }

  /// Whether a new session has started since the last finish, so it is too
  /// late to check in about it.
  bool get _newSessionStarted => switch (_timer.state) {
    TimerArming() || TimerRunning() || TimerPaused() => true,
    TimerIdle() || TimerFinished() => false,
  };

  /// Logs [session] as stopped when the timer stopped it.
  void _onStopped(Session session) =>
      unawaited(_log(session, SessionOutcome.stopped, endedAt: _clock.now()));

  /// Logs [session] as interrupted when the user escaped its lock: now
  /// rather than at its end, as the app may be closed before then.
  void _onEscaped(Session session) {
    unawaited(_log(session, SessionOutcome.interrupted, endedAt: _clock.now()));
    _escapedSince = session.startedAt;
  }

  /// Whether the user escaped [session]'s lock, so it is interrupted
  /// however it ends.
  bool _wasEscaped(Session session) => session.startedAt == _escapedSince;

  /// Logs that [session] ended with [outcome], unless it was logged when
  /// the user escaped it.
  Future<void> _log(
    Session session,
    SessionOutcome outcome, {
    required DateTime endedAt,
    int? taskId,
  }) async {
    if (_wasEscaped(session)) return;
    await _progress.record(
      SessionRecord.of(
        session,
        outcome: outcome,
        endedAt: endedAt,
        taskId: taskId,
      ),
    );
  }

  /// Logs the session as completed and hops the cube while the ring bursts
  /// and refills. Either kind checks in on the current task, if any. A
  /// focus session, which so counts as one of today's rounds, then rolls
  /// the cube with auto cycle on to the break face it picks, once the hop
  /// is over and the check-in answered.
  Future<void> _onFinished(TimerFinished finish) async {
    final session = finish.session;
    final isFocus = finish.face.kind == FaceKind.focus;
    final task = _progress.currentTask;
    final recording = _log(
      session,
      SessionOutcome.completed,
      endedAt: session.endsAt,
      taskId: isFocus ? task?.id : null,
    );
    FaceSlot? breakFace;
    if (isFocus) {
      breakFace = _autoCycle.breakAfterFocus(
        _faces.all,
        isRound: !_wasEscaped(session),
      );
    }
    final hopping = _turner.hop();
    var finishedPlan = false;
    if (task == null) {
      unawaited(recording);
    } else {
      // The answer never changes the log: it is written first.
      await recording;
      if (_disposed || _newSessionStarted) return;
      if (isFocus) {
        finishedPlan = await _checkInAfterFocus(task, endedAt: session.endsAt);
      } else {
        await _checkInAfterBreak(task, endedAt: session.endsAt);
      }
    }
    await hopping;
    if (_disposed || _timer.state != finish) return;
    if (breakFace != null) await _startBreak(breakFace);
    if (finishedPlan && !_disposed) _planFinished.add(null);
  }

  /// Rolls the cube to the break face in [slot], which starts its break as
  /// it lands. A locked session can finish with that face already in front
  /// (`LockedFocus`): then there is nothing to land, so it is armed here.
  Future<void> _startBreak(FaceSlot slot) async {
    if (_turner.orientation.activeFace == slot) {
      _timer.arm(_faces.faceIn(slot));
    } else {
      await _turner.rollTo(slot);
    }
  }

  /// Asks `Done with [task]?` of a focus session that ended at [endedAt];
  /// Done marks [task] done. True when that was the plan's last open task.
  Future<bool> _checkInAfterFocus(
    Task task, {
    required DateTime endedAt,
  }) async {
    if (!await _movesOn(CheckInKind.afterFocus, task, endedAt: endedAt)) {
      return false;
    }
    final finishesPlan = _progress.progress.plan.isLastOpen(task);
    final tasks = _tasks;
    if (tasks == null) return false;
    final saved = await tasks.saveTask(task.copyWith(status: TaskStatus.done));
    return finishesPlan && saved is TaskSaved;
  }

  /// Asks `Back to [task]?` of a break that ended at [endedAt]; Switch
  /// task moves the next open task first in the order, so it becomes
  /// current. With one open task there is nothing to switch to, and Switch
  /// task acts as Continue.
  Future<void> _checkInAfterBreak(
    Task task, {
    required DateTime endedAt,
  }) async {
    if (!await _movesOn(CheckInKind.afterBreak, task, endedAt: endedAt)) {
      return;
    }
    final switched = _progress.switchedTasks;
    if (switched.isNotEmpty) await _tasks?.saveTasks(switched);
  }

  /// Asks a check-in of [kind] about [task] for a session that ended at
  /// [endedAt]; true once it is answered [CheckInAnswer.moveOn], unless
  /// this was disposed meanwhile.
  Future<bool> _movesOn(
    CheckInKind kind,
    Task task, {
    required DateTime endedAt,
  }) async {
    final answer = await _checkIn.ask(
      CheckIn.after(endedAt, kind: kind, task: task),
    );
    return !_disposed && answer == CheckInAnswer.moveOn;
  }

  /// Stops following the timer; a finish under way stops after its hop.
  void dispose() {
    _disposed = true;
    _timer.removeListener(_onTimerChanged);
    unawaited(_stoppedLogging.cancel());
    unawaited(_escapedLogging.cancel());
    unawaited(_planFinished.close());
  }
}
