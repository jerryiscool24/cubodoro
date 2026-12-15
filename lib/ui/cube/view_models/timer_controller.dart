import 'dart:async';

import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The timer behind the cube: arms a face, runs its session, and alerts at
/// the end. Owned by `CubeViewModel`, which tells it where the cube lands.
///
/// [arm] starts an arm; after [TimerArming.duration] on the [Clock] its
/// session runs, and it finishes at the session's end. While a face arms or
/// runs, a ticker reads the [Clock] each frame to move the timer on and
/// update [ringLit] and [remaining]; it never counts time itself. In the
/// background ([appLifecycleChanged]) that ticker stops; on resume the timer
/// catches up with the [Clock]. Nothing about a session is persisted, so a
/// new controller is always idle and cancels any notification a killed
/// session left scheduled.
///
/// While a session runs, a [Notifications] notification is scheduled for
/// its end (permission is asked for when the first session starts);
/// stopping or pausing cancels it and resuming reschedules it. A session
/// that runs out with the app open plays the [Alerts] chime and the
/// vibration for its face's kind instead.
class TimerController extends ChangeNotifier {
  /// Creates an idle timer.
  new({
    required this._clock,
    required this._notifications,
    required this._alerts,
  }) {
    _ticker = Ticker((_) => _sync());
    // Nothing about a session survives a restart, so neither may its
    // notification.
    unawaited(_notifications.cancelSessionEnd());
  }

  final Clock _clock;
  final Notifications _notifications;
  final Alerts _alerts;
  final _stopped = StreamController<Session>.broadcast();
  final _ringLit = ValueNotifier<double>(0);
  final _remaining = ValueNotifier<Duration>(Duration.zero);

  /// Runs while a face arms or runs, to move [state] on with the [Clock]
  /// and repaint the ring. Stopped otherwise, so an idle cube costs nothing.
  late final Ticker _ticker;

  TimerState _state = const TimerIdle();
  bool _inBackground = false;
  bool _permissionAsked = false;

  /// Whether a notification is pending for the session the current arm
  /// will start, scheduled because the app left the foreground mid-arm.
  bool _armNotified = false;
  bool _disposed = false;

  /// The face whose arm [cancelArm] cancelled, until the cube lands.
  Face? _cancelledArm;

  /// Where the timer is: idle, arming a face, or running, paused or
  /// finished a session. Listeners are notified when it changes state, not
  /// on every frame.
  TimerState get state => _state;

  /// How much of the ring around the timed face ([TimerState.face]) is lit,
  /// 0 to 1: it fills over the arm, then drains as the session runs.
  /// Changes every frame while arming or running; give it to a painter as
  /// its repaint listenable so nothing else rebuilds.
  ValueListenable<double> get ringLit => _ringLit;

  /// The time to show on the timed face, in whole seconds rounded up: the
  /// face's full length while arming, then the session's time left.
  /// Changes once a second while running.
  ValueListenable<Duration> get remaining => _remaining;

  /// Fires with each session stopped before its end by [arm]: it ended
  /// incomplete and does not count as done. A session that ran out
  /// finishes instead ([TimerFinished]).
  Stream<Session> get stopped => _stopped.stream;

  /// The cube landed on [face] (null for the Clock face): cancels any arm,
  /// stops any session, and arms [face].
  void arm(Face? face) {
    _cancelledArm = null;
    // Catch up first, so a session that ran out finishes rather than stops.
    _sync();
    final now = _clock.now();
    switch (_state) {
      case TimerRunning(:final session) || TimerPaused(:final session):
        _stop(session);
      case TimerIdle() || TimerArming() || TimerFinished():
        break;
    }
    _set(
      face == null ? const TimerIdle() : TimerArming(face: face, since: now),
      now: now,
    );
  }

  /// The cube started to move off an arming face: cancels the arm, so no
  /// session starts. [restoreArm] arms the face again.
  void cancelArm() {
    if (_state case TimerArming(:final face)) {
      _cancelledArm = face;
      _set(const TimerIdle(), now: _clock.now());
    }
  }

  /// The cube came back to rest without landing on another face: arms
  /// afresh the face whose arm [cancelArm] cancelled, if any.
  void restoreArm() {
    if (_cancelledArm case final face?) arm(face);
  }

  /// Pauses a running session, or resumes a paused one with the time it
  /// had left. Does nothing otherwise; one that just ran out finishes.
  void togglePause() {
    _sync();
    final now = _clock.now();
    switch (_state) {
      case TimerRunning(:final session):
        _set(TimerPaused(session.pauseAt(now)), now: now);
      case TimerPaused(:final session):
        _set(TimerRunning(session.resumeAt(now)), now: now);
      case TimerIdle() || TimerArming() || TimerFinished():
        return;
    }
  }

  /// Drops a running or paused session as if it never was: [stopped] does
  /// not fire.
  void discard() {
    if (_state is! TimerRunning && _state is! TimerPaused) return;
    unawaited(_notifications.cancelSessionEnd());
    _set(const TimerIdle(), now: _clock.now());
  }

  /// The app moved to lifecycle [state].
  ///
  /// Any state but [AppLifecycleState.resumed] puts the timer in the
  /// background: its ticker stops, so nothing runs in the user's pocket.
  /// An arm left mid-way completes on the [Clock] all the same, so its
  /// session's notification is scheduled now.
  ///
  /// On resume the timer is recomputed from the [Clock], finishing a
  /// session whose end passed while away, and the ticker restarts if still
  /// live. A session still running has its notification rescheduled, which
  /// upgrades it to an exact alarm if the user allowed one while away.
  void appLifecycleChanged(AppLifecycleState state) {
    final background = state != AppLifecycleState.resumed;
    if (background == _inBackground) return;
    _inBackground = background;
    if (background) {
      _ticker.stop();
      if (_state case final TimerArming arming) {
        _armNotified = true;
        unawaited(_notifications.scheduleSessionEnd(arming.start()));
      }
    } else {
      final wasRunning = _state is TimerRunning;
      // A session that ran out while away has already been notified.
      _sync(alert: false);
      _updateTicker();
      if (_state case TimerRunning(:final session) when wasRunning) {
        unawaited(_scheduleEnd(session));
      }
    }
  }

  /// Stops [session] before its end, as incomplete ([stopped]), and
  /// cancels its notification.
  void _stop(Session session) {
    _stopped.add(session);
    unawaited(_notifications.cancelSessionEnd());
  }

  /// Moves [state] on to wherever the [Clock] says it is now: an arm that
  /// has run its course starts its session, and a session past its end
  /// finishes. Then brings [ringLit] and [remaining] up to date. A session
  /// that finishes chimes and vibrates unless [alert] is false.
  void _sync({bool alert = true}) {
    final now = _clock.now();
    var next = _state;
    if (next is TimerArming && next.isCompleteAt(now)) {
      next = TimerRunning(next.start());
    }
    if (next is TimerRunning && next.session.isOverAt(now)) {
      next = TimerFinished(next.session);
    }
    if (next != _state) {
      _set(next, now: now, alert: alert);
    } else {
      _show(now);
    }
  }

  void _set(TimerState state, {required DateTime now, bool alert = true}) {
    final previous = _state;
    _state = state;
    _show(now);
    _updateTicker();
    notifyListeners();
    _alertOn(previous, state, alert: alert);
  }

  /// Keeps the session-end notification in step with a change of [state]
  /// from [previous] to [next], and, if [alert], chimes and vibrates for a
  /// session that just finished.
  void _alertOn(TimerState previous, TimerState next, {required bool alert}) {
    if (previous is TimerArming) {
      final armNotified = _armNotified;
      _armNotified = false;
      if (armNotified && (next is TimerIdle || next is TimerArming)) {
        // The arm scheduled for its session will never start it.
        unawaited(_notifications.cancelSessionEnd());
      }
    }
    switch ((previous, next)) {
      case (TimerArming() || TimerPaused(), TimerRunning(:final session)):
        unawaited(_scheduleEnd(session));
      case (TimerRunning(), TimerPaused()):
        unawaited(_notifications.cancelSessionEnd());
      case (TimerArming() || TimerRunning(), TimerFinished(:final session))
          when alert:
        // The chime takes over from the notification due now.
        unawaited(_notifications.cancelSessionEnd());
        unawaited(_alerts.playChime());
        unawaited(_alerts.vibrate(session.end));
      default:
        break;
    }
  }

  /// Runs the ticker only while [state] is live and the app is in the
  /// foreground.
  void _updateTicker() {
    final live =
        !_inBackground && (_state is TimerArming || _state is TimerRunning);
    if (live && !_ticker.isActive) {
      _ticker.start();
    } else if (!live && _ticker.isActive) {
      _ticker.stop();
    }
  }

  /// Schedules the notification for the end of [session], first asking
  /// for permission if this is the first session to start. Schedules
  /// nothing if the session stopped or paused while the user answered.
  Future<void> _scheduleEnd(Session session) async {
    if (!_permissionAsked) {
      _permissionAsked = true;
      await _notifications.requestPermission();
      final current = _state;
      if (_disposed || current is! TimerRunning || current.session != session) {
        return;
      }
    }
    await _notifications.scheduleSessionEnd(session);
  }

  /// Updates [ringLit] and [remaining] for [state] at [now].
  void _show(DateTime now) {
    final (lit, shown) = switch (_state) {
      TimerIdle() => (0.0, Duration.zero),
      final TimerArming arming => (
        arming.progressAt(now),
        arming.face.duration,
      ),
      TimerRunning(:final session) || TimerPaused(:final session) => (
        session.fractionLeftAt(now),
        _wholeSecondsUp(session.remainingAt(now)),
      ),
      TimerFinished() => (0.0, Duration.zero),
    };
    _ringLit.value = lit.clamp(0.0, 1.0);
    _remaining.value = shown;
  }

  /// [time] rounded up to a whole second, so a session shows its full
  /// length at the start and 00:00 only once it is over.
  static Duration _wholeSecondsUp(Duration time) => Duration(
    seconds: (time.inMicroseconds / Duration.microsecondsPerSecond).ceil(),
  );

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    _ringLit.dispose();
    _remaining.dispose();
    unawaited(_stopped.close());
    super.dispose();
  }
}
