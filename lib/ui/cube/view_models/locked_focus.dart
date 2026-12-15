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
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';
import 'package:cubodoro/ui/settings/view_models/focus_lock_setting.dart';
import 'package:flutter/foundation.dart';

/// Focus lock at work on the cube (#62). Owned by `CubeViewModel`.
///
/// **The block.** With the [FocusLockSetting] on, other apps are blocked
/// until the session's end while a focus session runs. A focus face left
/// arming as the app leaves the front starts its session there, so other
/// apps are blocked at once; pinning ([FocusLockService.pinsApp]) has to
/// wait for the user's return. The block lifts as
/// the Clock face or a break face lands, and when the session pauses, ends
/// or the setting goes off. It comes back as the session's own face lands
/// again or it resumes.
///
/// **The session.** Once the block has taken hold, flipping away no longer
/// stops the session: it runs on with another face in front ([isAway]),
/// and a 3-second hold on the Clock face ends it ([holdStart],
/// [endFocus]). A session whose lock failed, was left with the system's
/// unpin gesture ([escaped]) or was turned off is a plain one again: a
/// flip stops it, and if it is away already it ends as that flip would
/// have ended it. It is not locked again unless the user turns Focus lock
/// back on. While a lock asked for again is not confirmed yet, a flip stops
/// the session too.
///
/// Nothing here may leave the user locked out: a lock that takes hold too
/// late is lifted, a failed unlock is tried again on every change and
/// resume, and a relaunch lifts what a killed session left.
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
    _timer.addListener(_onTimerChanged);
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
  StreamSubscription<FocusLockEvent>? _events;

  /// When the session whose block took hold started, which tells it from
  /// any other. Null again while a new lock for it is not confirmed.
  DateTime? _heldSince;

  /// When the session that became a plain one started, if any.
  DateTime? _plainSince;

  /// Whether the Clock face or a break face landed since the session's own
  /// face last did.
  bool _lifted = false;

  /// The end of the last lock asked for, or null since the last unlock.
  DateTime? _until;

  /// Whether a lock may be in place.
  bool _engaged = false;

  /// Whether the app is not in front.
  bool _inBackground = false;

  /// Counts the calls to the platform, so an answer to an old one is told
  /// from the latest.
  int _calls = 0;
  bool _wasOn = false;
  bool _disposed = false;

  FaceSlot get _activeFace => _turner.orientation.activeFace;

  /// The session running or paused, if any.
  Session? get _session => switch (_timer.state) {
    TimerRunning(:final session) || TimerPaused(:final session) => session,
    TimerIdle() || TimerArming() || TimerFinished() => null,
  };

  /// The session, if it takes a hold to end.
  Session? get _held => switch (_session) {
    final session? when setting.isOn && session.startedAt == _heldSince =>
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
  bool landOn(FaceSlot slot) {
    final session = _held;
    if (session == null) return false;
    if (slot == session.face.slot) {
      _lifted = false;
    } else if (_faces.faceIn(slot)?.kind != FaceKind.focus) {
      _lifted = true;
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
    if (_session == null) _lifted = false;
    if (_held == null) _hold.cancel();
    _follow();
  }

  void _onSettingChanged() {
    final isOn = setting.isOn;
    if (isOn && !_wasOn) {
      _events ??= _service.events.listen(_onEvent);
      // A killed session may have left its lock in place.
      _engaged = true;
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
            !_lifted &&
            session.startedAt != _plainSince &&
            session.face.kind == FaceKind.focus =>
      session,
    _ => null,
  };

  /// Brings the platform's lock in step with [_wanted].
  void _follow() {
    final wanted = _wanted;
    if (wanted == null) {
      if (_engaged) unawaited(_unlock());
    } else if (wanted.endsAt != _until) {
      unawaited(_lock(wanted));
    }
  }

  Future<void> _lock(Session session) async {
    final until = session.endsAt;
    final call = ++_calls;
    _engaged = true;
    _until = until;
    // An earlier lock was lifted, so nothing holds the session until this
    // one has: Android can't tell a declined prompt from one still open.
    _heldSince = null;
    final result = await _service.lock(until: until);
    if (call != _calls) {
      // Left meanwhile, so the unlock may have come before the lock took
      // hold, as while the user was asked to confirm it.
      if (_disposed || _wanted == null) await _unlock();
      // A declined lock may fail only now that it is lifted.
      final isSame = session.startedAt == _session?.startedAt;
      if (!_disposed && !result.isSuccess && isSame) _release(session);
      return;
    }
    if (!result.isSuccess) return _release(session);
    _heldSince = session.startedAt;
    notifyListeners();
  }

  Future<void> _unlock() async {
    final call = ++_calls;
    _until = null;
    final result = await _service.unlock();
    if (call == _calls && result.isSuccess) _engaged = false;
  }

  /// Makes [session] a plain one, which is not locked and a flip stops. If
  /// it is under way with another face in front already, that face lands
  /// now as it would have.
  void _release(Session? session) {
    _heldSince = null;
    _plainSince = session?.startedAt;
    if (_session case final session? when session.face.slot != _activeFace) {
      _timer.arm(_faces.faceIn(_activeFace));
    }
    _follow();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer.removeListener(_onTimerChanged);
    setting.removeListener(_onSettingChanged);
    unawaited(_events?.cancel());
    unawaited(_escaped.close());
    if (_engaged) unawaited(_unlock());
    _hold.dispose();
    setting.dispose();
    super.dispose();
  }
}
