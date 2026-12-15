import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_faces.dart';
import 'package:cubodoro/ui/cube/view_models/cube_turner.dart';
import 'package:cubodoro/ui/cube/view_models/hold_to_end.dart';
import 'package:cubodoro/ui/cube/view_models/session_lock.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';
import 'package:cubodoro/ui/settings/view_models/focus_lock_setting.dart';
import 'package:flutter/foundation.dart';

/// Focus lock at work on the cube (#62). Owned by `CubeViewModel`.
///
/// **The block.** With the [FocusLockSetting] on, other apps are blocked
/// until the session's end while a focus session runs. A focus face left
/// arming as the app leaves the front starts its session there, so other
/// apps are blocked at once; pinning ([FocusLockService.pinsApp]) has to
/// wait for the user's return. The block lifts as the Clock face or a break
/// face lands, and when the session pauses, ends or the setting goes off.
/// It comes back as the session's own face lands again or it resumes.
///
/// **The session.** Once the block has taken hold, flipping away no longer
/// stops the session: it goes on with another face in front ([isAway]),
/// and a 3-second hold on the Clock face ends it ([holdStart],
/// [endFocus]). It counts down only while other apps are blocked, so a
/// landing that lifts the block pauses it until its own face lands again.
/// A session whose lock failed, was left with the system's unpin gesture
/// ([escaped]) or was turned off is a plain one again: a
/// flip stops it, and if it is away already it ends as that flip would
/// have ended it. It is not locked again unless the user turns Focus lock
/// back on. While a lock asked for again is not confirmed yet, a flip stops
/// the session too. A session that should be locked and isn't goes on, but
/// says so ([isNotLocked]).
///
/// Nothing here may leave the user locked out: a lock that takes hold too
/// late is lifted, a failed unlock is tried again on every change and
/// resume ([SessionLock]), and a relaunch lifts what a killed session left.
class LockedFocus extends ChangeNotifier {
  /// Loads the [setting] from [settings] and starts following it and the
  /// [_timer].
  new({
    required SettingsRepository settings,
    required this._service,
    required this._timer,
    required this._turner,
    required this._faces,
    required Clock clock,
  }) : setting = FocusLockSetting(settings: settings, service: _service) {
    _hold = HoldToEnd(clock: clock, onHeld: endFocus);
    _lock = SessionLock(service: _service, clock: clock, onAnswer: _onAnswer);
    _timer
      ..addListener(_onTimerChanged)
      ..remaining.addListener(_checkOverdue);
    setting.addListener(_onSettingChanged);
  }

  /// Whether Focus lock is on, and the permission it needs.
  final FocusLockSetting setting;

  final FocusLockService _service;
  final TimerController _timer;
  final CubeTurner _turner;
  final CubeFaces _faces;

  /// Sync, so an escape is logged before the stop it may lead to.
  final _escaped = StreamController<Session>.broadcast(sync: true);
  late final HoldToEnd _hold;
  late final SessionLock _lock;
  StreamSubscription<FocusLockEvent>? _events;

  /// When the session whose block took hold started, which tells it from
  /// any other.
  DateTime? _heldSince;

  /// When the session that became a plain one started, if any.
  DateTime? _plainSince;

  /// Whether it became one because its lock failed.
  bool _lockFailed = false;

  /// Whether the Clock face or a break face paused the session as it landed,
  /// so the session's own face resumes it. Not for a pause of the user's.
  bool _pausedAway = false;

  /// Whether the app is not in front.
  bool _inBackground = false;

  bool _wasOn = false;

  FaceSlot get _activeFace => _turner.orientation.activeFace;

  /// The session running or paused, if any.
  Session? get _session => switch (_timer.state) {
    TimerRunning(:final session) || TimerPaused(:final session) => session,
    TimerIdle() || TimerArming() || TimerFinished() => null,
  };

  /// The session, if it takes a hold to end. While it is being locked again
  /// nothing holds it: the user may have declined, which Android can't tell
  /// from a prompt still open.
  Session? get _held => switch (_session) {
    final session?
        when setting.isOn &&
            session.startedAt == _heldSince &&
            !_lock.isPending =>
      session,
    _ => null,
  };

  /// Whether a locked session goes on with another face than its own in
  /// front.
  bool get isAway => switch (_held) {
    final session? => session.face.slot != _activeFace,
    null => false,
  };

  /// Whether a hold would end a locked session: it [isAway] and the Clock
  /// face is in front, at rest.
  bool get canEnd => isAway && _activeFace == FaceSlot.clock && _turner.isIdle;

  /// Whether a focus session runs unlocked though Focus lock is on: its
  /// lock failed, or has gone unconfirmed for [SessionLock.confirmGrace].
  /// Not after a lock the app lifted or the user left ([escaped]).
  bool get isNotLocked => switch (_timer.state) {
    TimerRunning(:final session) when setting.isOn =>
      _lock.isOverdue || (_lockFailed && session.startedAt == _plainSince),
    _ => false,
  };

  /// Fires with each locked session the user left with the system's unpin
  /// gesture, before it goes on (or ends) as a plain one.
  Stream<Session> get escaped => _escaped.stream;

  /// How far through the hold the finger is ([HoldToEnd.progress]).
  ValueListenable<double> get holdProgress => _hold.progress;

  /// A finger touched down: starts the hold, if there is a session to end
  /// ([canEnd]).
  void holdStart() {
    if (canEnd) _hold.start();
  }

  /// The finger lifted, dragged or was taken away before the hold was
  /// over: the session goes on.
  void holdCancel() => _hold.cancel();

  /// Ends the locked session early, as stopped: what a whole hold does,
  /// and a screen reader's action does at once. Does nothing unless
  /// [canEnd].
  void endFocus() {
    if (canEnd) _timer.arm(null);
  }

  /// The face in [slot] landed. Returns whether a locked session goes on
  /// regardless, so the landing must neither stop it nor arm the face.
  ///
  /// The Clock face or a break face pauses it, which lifts the block; its
  /// own face resumes it. Another focus face changes nothing.
  bool landOn(FaceSlot slot) {
    final session = _held;
    if (session == null) return false;
    if (slot == session.face.slot) {
      if (_pausedAway) _timer.togglePause();
      _pausedAway = false;
    } else if (_faces.faceIn(slot)?.kind != FaceKind.focus &&
        !session.isPaused) {
      _pausedAway = true;
      _timer.togglePause();
      // It ran out just as the face landed.
      if (_session == null) return false;
    }
    _follow();
    notifyListeners();
    return true;
  }

  /// The app moved to lifecycle [state]: leaving the front gives a hold
  /// up, and locks for a face still arming if it can; coming back tries a
  /// failed unlock again. Call it once the [TimerController] knows.
  void appLifecycleChanged(AppLifecycleState state) {
    _inBackground = state != AppLifecycleState.resumed;
    if (_inBackground) holdCancel();
    _follow();
  }

  void _onTimerChanged() {
    if (_session == null) _pausedAway = false;
    if (_held == null) _hold.cancel();
    _follow();
  }

  void _onSettingChanged() {
    final isOn = setting.isOn;
    if (isOn && !_wasOn) {
      _events ??= _service.events.listen(_onEvent);
      _lock.expectLeftover();
      _plainSince = null;
    }
    _wasOn = isOn;
    _follow();
    if (!isOn) _release(_session);
  }

  void _onEvent(FocusLockEvent event) {
    if (event != FocusLockEvent.unpinned) return;
    if (_held case final session?) _escaped.add(session);
    _release(_session);
  }

  /// The session running, or about to with the app not in front, where
  /// nothing here hears of its start.
  Session? get _startedSession => switch (_timer.state) {
    TimerRunning(:final session) => session,
    final TimerArming arming when _inBackground && !_service.pinsApp =>
      arming.start(),
    _ => null,
  };

  /// The session to lock until the end of, or null when nothing should be
  /// locked.
  Session? get _wanted => switch (_startedSession) {
    final session?
        when setting.isOn &&
            session.startedAt != _plainSince &&
            session.face.kind == FaceKind.focus =>
      session,
    _ => null,
  };

  /// Brings the platform's lock in step with [_wanted].
  void _follow() => _lock.follow(_wanted);

  /// The lock of [session] took hold, or failed if it [holds] false.
  void _onAnswer(Session session, {required bool holds}) {
    final current = _session ?? _startedSession;
    if (current?.startedAt != session.startedAt) return;
    if (!holds) return _release(session, lockFailed: true);
    _heldSince = session.startedAt;
    notifyListeners();
  }

  /// Once a second while a session runs: tells once its lock is overdue.
  void _checkOverdue() {
    if (_lock.checkOverdue()) notifyListeners();
  }

  /// Makes [session] a plain one, which is not locked and a flip stops. If
  /// it is under way with another face in front already, that face lands
  /// now as it would have.
  void _release(Session? session, {bool lockFailed = false}) {
    _heldSince = null;
    _plainSince = session?.startedAt;
    _lockFailed = lockFailed;
    if (_session case final session? when session.face.slot != _activeFace) {
      _timer.arm(_faces.faceIn(_activeFace));
    }
    _follow();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer
      ..removeListener(_onTimerChanged)
      ..remaining.removeListener(_checkOverdue);
    setting.removeListener(_onSettingChanged);
    unawaited(_events?.cancel());
    unawaited(_escaped.close());
    _lock.dispose();
    _hold.dispose();
    setting.dispose();
    super.dispose();
  }
}
