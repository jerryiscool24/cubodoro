import 'dart:async';

import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/timer/session.dart';

/// Keeps the platform's lock in step with the session to lock: the calls,
/// and what became of them. Owned by `LockedFocus`, which decides what to
/// lock ([follow]).
///
/// The platform may answer late, as when the user is asked to confirm, or
/// only once the lock is lifted: Android can't tell a declined prompt from
/// one still open. A lock that takes hold too late is lifted, and a failed
/// unlock is tried again each time nothing is to be locked.
class SessionLock {
  /// Locks with [_service]. [_onAnswer] is called with each session whose
  /// lock took hold or failed, unless another lock replaced it.
  new({required this._service, required this._clock, required this._onAnswer});

  /// How long a lock may wait for its answer before it counts as not in
  /// place ([isOverdue]): enough to read the system's prompt and tap.
  static const confirmGrace = Duration(seconds: 10);

  final FocusLockService _service;
  final Clock _clock;
  final void Function(Session session, {required bool holds}) _onAnswer;

  /// The session of the last lock asked for, or null since the last unlock.
  Session? _wanted;

  /// When the lock still waiting for its answer was asked for.
  DateTime? _askedAt;
  bool _isOverdue = false;

  /// Whether a lock may be in place.
  bool _engaged = false;

  /// Counts the calls to the platform, so an answer to an old one is told
  /// from the latest.
  int _calls = 0;
  bool _disposed = false;

  /// Whether a lock is still waiting for its answer, so it can't be relied
  /// on.
  bool get isPending => _askedAt != null;

  /// Whether a lock has waited for its answer for [confirmGrace], as of the
  /// last [checkOverdue].
  bool get isOverdue => _isOverdue;

  /// Looks at the [Clock]; returns whether the lock just became
  /// [isOverdue].
  bool checkOverdue() {
    final asked = _askedAt;
    if (asked == null || _isOverdue) return false;
    return _isOverdue = _clock.now().difference(asked) >= confirmGrace;
  }

  /// Locks until the end of [wanted], or unlocks if it is null. Does
  /// nothing if that is how it is already.
  void follow(Session? wanted) {
    final isSame = wanted?.endsAt == _wanted?.endsAt;
    _wanted = wanted;
    if (wanted == null) {
      if (_engaged) unawaited(_unlock());
    } else if (!isSame) {
      unawaited(_lock(wanted));
    }
  }

  /// Has the next [follow] of nothing unlock even if nothing was locked
  /// here, as a killed session may have left its lock in place.
  void expectLeftover() => _engaged = true;

  Future<void> _lock(Session session) async {
    final call = ++_calls;
    _engaged = true;
    _setAsked(_clock.now());
    final result = await _service.lock(until: session.endsAt);
    if (call == _calls) {
      _setAsked(null);
    } else {
      // Replaced: the new lock's answer is the one that counts.
      if (_wanted != null) return;
      // Left meanwhile, so the unlock may have come before the lock took
      // hold, as while the user was asked to confirm it.
      await _unlock();
      // A declined lock may fail only now that it is lifted.
      if (_disposed || result.isSuccess) return;
    }
    _onAnswer(session, holds: result.isSuccess);
  }

  Future<void> _unlock() async {
    final call = ++_calls;
    _setAsked(null);
    final result = await _service.unlock();
    if (call == _calls && result.isSuccess) _engaged = false;
  }

  void _setAsked(DateTime? at) {
    _askedAt = at;
    _isOverdue = false;
  }

  /// Lifts the lock for good.
  void dispose() {
    _disposed = true;
    follow(null);
  }
}
