import 'package:cubodoro/domain/focus_lock/lock_change.dart';
import 'package:cubodoro/domain/focus_lock/lock_effect.dart';
import 'package:cubodoro/domain/focus_lock/lock_scene.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:meta/meta.dart';

/// The rules of Focus lock (#62): what it does to a session.
///
/// **The block.** With Focus lock on, other apps are blocked until the
/// session's end while a focus session runs ([toLock]). A focus face left
/// arming as the app leaves the front starts its session there, so other
/// apps are blocked at once; pinning has to wait for the user's return. The
/// block lifts as the Clock face or a break face lands, and when the
/// session pauses, ends or Focus lock goes off. It comes back as the
/// session's own face lands again or it resumes.
///
/// **The session.** Once the block has taken hold, flipping away no longer
/// stops the session: it goes on with another face in front ([isAway]). It
/// counts down only while other apps are blocked, so a landing that lifts
/// the block pauses it until its own face lands again. A session whose lock
/// failed, was left with the system's unpin gesture ([wasEscaped]) or was
/// turned off is a plain one again: a flip stops it, and if it is away
/// already it ends as that flip would have ended it. It is not locked again
/// unless the user turns Focus lock back on. While a lock asked for again is
/// not confirmed yet, a flip stops the session too. A session that should be
/// locked and isn't goes on, but says so ([isNotLocked]).
///
/// Immutable: [on] answers with the rules from then on. All it remembers is
/// what became of the last session it heard of.
@immutable
final class LockRules {
  /// The rules before anything is known of any session.
  const new() : _record = null;

  const new _(_LockRecord this._record);

  final _LockRecord? _record;

  /// What follows from [change] in [scene]: the rules from then on, and what
  /// to do, in order. Keep the rules before doing any of it.
  ({LockRules rules, List<LockEffect> effects}) on(
    LockChange change,
    LockScene scene,
  ) => switch (change) {
    FaceLanded() => _onLanded(scene),
    LockAnswered(:final session, :final holds) => _onAnswered(
      session,
      scene,
      holds: holds,
    ),
    Unpinned() => _release(
      _underWay(scene),
      scene,
      _Standing.plain,
      escapes: _held(scene) != null,
    ),
    LockTurnedOff() => _release(_underWay(scene), scene, _Standing.plain),
    LockTurnedOn() => _onTurnedOn(),
  };

  /// The session to lock until the end of, or null when nothing should be
  /// locked.
  Session? toLock(LockScene scene) => switch (_startedSession(scene)) {
    final session?
        when scene.isOn &&
            session.face.kind == FaceKind.focus &&
            !_recordOf(session).standing.isPlain =>
      session,
    _ => null,
  };

  /// Whether a locked session goes on with another face than its own in
  /// front.
  bool isAway(LockScene scene) => switch (_held(scene)) {
    final session? => !_isInFront(session, scene),
    null => false,
  };

  /// Whether a session runs unlocked though Focus lock is on: its lock
  /// failed, or has waited for its answer for too long. Not after a lock
  /// that was lifted or that the user left.
  bool isNotLocked(LockScene scene) => switch (scene.timer) {
    TimerRunning(:final session) when scene.isOn =>
      scene.isLockOverdue ||
          _recordOf(session).standing == _Standing.lockFailed,
    _ => false,
  };

  /// Whether the user left the lock of [session] with the system's unpin
  /// gesture. Remembered until another session's lock is answered or lost.
  bool wasEscaped(Session session) => _recordOf(session).isEscaped;

  /// What is remembered of [session], which is nothing if the last session
  /// heard of was another.
  _LockRecord _recordOf(Session session) => switch (_record) {
    final record? when record.startedAt == session.startedAt => record,
    _ => _LockRecord(session.startedAt),
  };

  /// The session running or paused, if any.
  Session? _underWay(LockScene scene) => switch (scene.timer) {
    TimerRunning(:final session) || TimerPaused(:final session) => session,
    TimerIdle() || TimerArming() || TimerFinished() => null,
  };

  /// The session running, or about to with the app not in front, where
  /// nothing hears of its start.
  Session? _startedSession(LockScene scene) => switch (scene.timer) {
    TimerRunning(:final session) => session,
    final TimerArming arming when scene.inBackground && !scene.pinsApp =>
      arming.start(),
    _ => null,
  };

  /// The session a flip doesn't stop, if any. While it is being locked again
  /// nothing holds it: the user may have declined, which Android can't tell
  /// from a prompt still open.
  Session? _held(LockScene scene) => switch (_underWay(scene)) {
    final session?
        when scene.isOn &&
            !scene.isLockPending &&
            _recordOf(session).standing == _Standing.held =>
      session,
    _ => null,
  };

  bool _isInFront(Session session, LockScene scene) =>
      session.face.slot == scene.front?.slot;

  ({LockRules rules, List<LockEffect> effects}) _onLanded(LockScene scene) {
    final session = _held(scene);
    if (session == null) return _unchanged([LockEffect.landFront]);
    final record = _recordOf(session);
    if (_isInFront(session, scene)) {
      if (!record.isPausedAway) return _unchanged();
      return (
        rules: LockRules._(record.copyWith(isPausedAway: false)),
        effects: [LockEffect.resume],
      );
    }
    if (_blocksApps(scene.front) || session.isPaused) return _unchanged();
    return (
      rules: LockRules._(record.copyWith(isPausedAway: true)),
      effects: [LockEffect.pause],
    );
  }

  /// Whether other apps stay blocked with [face] in front.
  static bool _blocksApps(Face? face) => face?.kind == FaceKind.focus;

  ({LockRules rules, List<LockEffect> effects}) _onAnswered(
    Session session,
    LockScene scene, {
    required bool holds,
  }) {
    final current = _underWay(scene) ?? _startedSession(scene);
    if (current?.startedAt != session.startedAt) return _unchanged();
    if (!holds) return _release(session, scene, _Standing.lockFailed);
    final record = _recordOf(session);
    if (record.standing.isPlain) return _unchanged();
    return (
      rules: LockRules._(record.copyWith(standing: _Standing.held)),
      effects: const [],
    );
  }

  ({LockRules rules, List<LockEffect> effects}) _onTurnedOn() {
    final record = _record;
    if (record == null || !record.standing.isPlain) return _unchanged();
    return (
      rules: LockRules._(record.copyWith(standing: _Standing.waiting)),
      effects: const [],
    );
  }

  /// Makes [session], if any, a plain one, [standing] saying why; it
  /// [escapes] if the user left its lock. If it is under way with another
  /// face in front, that face lands now as it would have.
  ({LockRules rules, List<LockEffect> effects}) _release(
    Session? session,
    LockScene scene,
    _Standing standing, {
    bool escapes = false,
  }) {
    if (session == null) return _unchanged();
    final record = _recordOf(session);
    return (
      rules: LockRules._(
        record.copyWith(
          standing: standing,
          isEscaped: record.isEscaped || escapes,
        ),
      ),
      effects: [
        if (escapes && !record.isEscaped) LockEffect.logEscape,
        if (_underWay(scene) != null && !_isInFront(session, scene))
          LockEffect.landFront,
      ],
    );
  }

  ({LockRules rules, List<LockEffect> effects}) _unchanged([
    List<LockEffect> effects = const [],
  ]) => (rules: this, effects: effects);
}

/// How a session stands with its lock.
enum _Standing {
  /// Its lock has not taken hold yet.
  waiting,

  /// Its lock took hold.
  held,

  /// It is not to be locked: the user left or turned off the lock.
  plain,

  /// It is not to be locked: its lock failed.
  lockFailed;

  /// Whether it is a session like any without Focus lock.
  bool get isPlain => this == plain || this == lockFailed;
}

/// What is remembered of one session.
@immutable
final class _LockRecord {
  const new(
    this.startedAt, {
    this.standing = _Standing.waiting,
    this.isPausedAway = false,
    this.isEscaped = false,
  });

  /// When the session started, which tells it from any other.
  final DateTime startedAt;

  final _Standing standing;

  /// Whether the Clock face or a break face paused it as it landed, so its
  /// own face resumes it. Not for a pause of the user's.
  final bool isPausedAway;

  /// Whether the user left its lock. Apart from [standing], as it can be
  /// locked again after that.
  final bool isEscaped;

  _LockRecord copyWith({
    _Standing? standing,
    bool? isPausedAway,
    bool? isEscaped,
  }) => _LockRecord(
    startedAt,
    standing: standing ?? this.standing,
    isPausedAway: isPausedAway ?? this.isPausedAway,
    isEscaped: isEscaped ?? this.isEscaped,
  );
}
