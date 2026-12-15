import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/focus_lock/lock_change.dart';
import 'package:cubodoro/domain/focus_lock/lock_effect.dart';
import 'package:cubodoro/domain/focus_lock/lock_rules.dart';
import 'package:cubodoro/domain/focus_lock/lock_scene.dart';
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
/// [LockRules] holds the rules of what it does to a session; this tells them
/// what happened and carries out what follows: it blocks other apps until
/// the session's end ([SessionLock]), and pauses, resumes or stops the
/// session as faces land ([landed]). A 3-second hold on the Clock face ends
/// a locked session early ([holdStart], [endFocus]).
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

  /// What Focus lock does to the session, from what happened so far.
  LockRules _rules = const LockRules();

  /// Whether the app is not in front.
  bool _inBackground = false;

  bool _wasOn = false;

  FaceSlot get _activeFace => _turner.orientation.activeFace;

  /// The session running or paused, if any.
  Session? get _session => switch (_timer.state) {
    TimerRunning(:final session) || TimerPaused(:final session) => session,
    TimerIdle() || TimerArming() || TimerFinished() => null,
  };

  /// What [_rules] decides from, now.
  LockScene get _scene => LockScene(
    timer: _timer.state,
    front: _faces.faceIn(_activeFace),
    isOn: setting.isOn,
    inBackground: _inBackground,
    pinsApp: _service.pinsApp,
    isLockPending: _lock.isPending,
    isLockOverdue: _lock.isOverdue,
  );

  /// Whether a locked session goes on with another face than its own in
  /// front ([LockRules.isAway]).
  bool get isAway => _rules.isAway(_scene);

  /// Whether a hold would end a locked session: it [isAway] and the Clock
  /// face is in front, at rest.
  bool get canEnd => isAway && _activeFace == FaceSlot.clock && _turner.isIdle;

  /// Whether a focus session runs unlocked though Focus lock is on: its
  /// lock failed, or has gone unconfirmed for [SessionLock.confirmGrace]
  /// ([LockRules.isNotLocked]).
  bool get isNotLocked => _rules.isNotLocked(_scene);

  /// Whether the user left the lock of [session] ([LockRules.wasEscaped]).
  bool wasEscaped(Session session) => _rules.wasEscaped(session);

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

  /// The face in front landed: it arms, stopping any session, unless a
  /// locked session goes on.
  void landed() => _apply(const FaceLanded());

  /// The app moved to lifecycle [state]: leaving the front gives a hold
  /// up, and locks for a face still arming if it can; coming back tries a
  /// failed unlock again. Call it once the [TimerController] knows.
  void appLifecycleChanged(AppLifecycleState state) {
    _inBackground = state != AppLifecycleState.resumed;
    if (_inBackground) holdCancel();
    _follow();
  }

  void _onTimerChanged() {
    if (!isAway) _hold.cancel();
    _follow();
  }

  void _onSettingChanged() {
    final isOn = setting.isOn;
    final wentOn = isOn && !_wasOn;
    _wasOn = isOn;
    if (wentOn) {
      _events ??= _service.events.listen(_onEvent);
      _lock.expectLeftover();
      _apply(const LockTurnedOn());
    } else if (isOn) {
      _follow();
    } else {
      _apply(const LockTurnedOff());
    }
  }

  void _onEvent(FocusLockEvent event) {
    if (event == FocusLockEvent.unpinned) _apply(const Unpinned());
  }

  void _onAnswer(Session session, {required bool holds}) =>
      _apply(LockAnswered(session, holds: holds));

  /// Brings the platform's lock in step with the session to lock.
  void _follow() => _lock.follow(_rules.toLock(_scene));

  /// Does what follows from [change].
  void _apply(LockChange change) {
    final (:rules, :effects) = _rules.on(change, _scene);
    // Kept first: the timer tells this of each effect as it happens.
    _rules = rules;
    effects.forEach(_carryOut);
    _follow();
    notifyListeners();
  }

  void _carryOut(LockEffect effect) {
    switch (effect) {
      case LockEffect.logEscape:
        if (_session case final session?) _escaped.add(session);
      case LockEffect.pause:
        _timer.togglePause();
        // It ran out just as the face landed.
        if (_session == null) _landFront();
      case LockEffect.resume:
        _timer.togglePause();
      case LockEffect.landFront:
        _landFront();
    }
  }

  void _landFront() => _timer.arm(_faces.faceIn(_activeFace));

  /// Once a second while a session runs: tells once its lock is overdue.
  void _checkOverdue() {
    if (_lock.checkOverdue()) notifyListeners();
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
