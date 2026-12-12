import 'dart:async';
import 'dart:math' as math;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The hub of the cube screen: the only thing the cube widgets talk to.
///
/// Owns the committed [orientation] and the drag in progress, and combines
/// the faces from [FacesRepository] with the cube maths. The active face is
/// always derived from [orientation], never stored.
///
/// While a finger drags, the cube turns with it ([dragDirection],
/// [dragProgress]). On release one [AnimationController] springs the turn on
/// to the next face or back to rest, then, on landing, squashes the cube
/// ([squashScale]) and ticks the [Haptics]. Input is ignored until both
/// finish ([acceptsInput]). How it all moves comes from [CubeMotion].
///
/// Landing on a duration face arms it ([timer]); after
/// [TimerArming.duration] on the [Clock] its session runs, and it finishes
/// at the session's end. Flipping away during the arm cancels it. While a
/// face arms or runs, a ticker reads the [Clock] each frame to move the
/// timer on and update [ringLit] and [remaining]; it never counts time
/// itself. In the background ([appLifecycleChanged]) that ticker stops;
/// on resume the timer catches up with the [Clock]. Nothing about a session
/// is persisted, so a cold start is always idle and cancels any notification
/// a killed session left scheduled.
///
/// While a session runs, a [Notifications] notification is scheduled for
/// its end (permission is asked for when the first session starts);
/// stopping or pausing cancels it and resuming reschedules it. A session
/// that runs out with the app open plays the [Alerts] chime and the
/// vibration for its face's kind instead.
class CubeViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading the faces.
  new({
    required this._facesRepository,
    required this._haptics,
    required this._clock,
    required this._notifications,
    required this._alerts,
    this._motion = CubeMotion.standard,
  }) {
    _controller = AnimationController.unbounded(vsync: const _Vsync())
      ..addListener(_onTick);
    _timerTicker = const _Vsync().createTicker((_) => _syncTimer());
    // Nothing about a session survives a restart, so neither may its
    // notification.
    unawaited(_notifications.cancelSessionEnd());
    unawaited(_loadFaces());
  }

  final FacesRepository _facesRepository;
  final Haptics _haptics;
  final Clock _clock;
  final Notifications _notifications;
  final Alerts _alerts;
  final CubeMotion _motion;
  final _landed = StreamController<FaceSlot>.broadcast();
  final _stopped = StreamController<Session>.broadcast();

  /// Drives the snap (turn progress) and then the squash (0 to 1).
  late final AnimationController _controller;

  /// Runs while a face arms or runs, to move [timer] on with the [Clock]
  /// and repaint the ring. Stopped otherwise, so an idle cube costs nothing.
  late final Ticker _timerTicker;

  TimerState _timer = const TimerIdle();
  final _ringLit = ValueNotifier<double>(0);
  final _remaining = ValueNotifier<Duration>(Duration.zero);

  CubeOrientation _orientation = CubeOrientation.initial;
  Map<FaceSlot, Face> _faces = Face.bySlot(Face.defaults);
  double _cubeSize = 1;
  Offset _travel = Offset.zero;
  FlipAxis? _axis;
  CubeTurn _turn = CubeGestureRules.rest;
  bool _dragging = false;
  _Phase _phase = _Phase.idle;
  FlipDirection? _snapDirection;
  FlipAxis? _landedAxis;
  bool _disposed = false;
  bool _inBackground = false;
  bool _permissionAsked = false;

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _orientation;

  /// The face toward the viewer: the selected face.
  FaceSlot get activeFace => _orientation.activeFace;

  /// The duration face in [slot], or null for the Clock face.
  Face? faceIn(FaceSlot slot) => _faces[slot];

  /// Clockwise quarter-turns that make [slot]'s content read upright.
  int uprightQuarterTurns(FaceSlot slot) =>
      _orientation.uprightQuarterTurns(slot);

  /// Where the timer is: idle, arming a face, or running, paused or
  /// finished a session. Listeners are notified when it changes state, not
  /// on every frame.
  TimerState get timer => _timer;

  /// How much of the ring around the timed face ([TimerState.face]) is lit,
  /// 0 to 1: it fills over the arm, then drains as the session runs.
  /// Changes every frame while arming or running; give it to a painter as
  /// its repaint listenable so nothing else rebuilds.
  ValueListenable<double> get ringLit => _ringLit;

  /// The time to show on the timed face, in whole seconds rounded up: the
  /// face's full length while arming, then the session's time left.
  /// Changes once a second while running.
  ValueListenable<Duration> get remaining => _remaining;

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _landed.stream;

  /// Fires with each session stopped before its end, as it was when the
  /// cube landed on another face: it ended incomplete and does not count as
  /// done. A session that ran out finishes instead ([TimerFinished]).
  Stream<Session> get stopped => _stopped.stream;

  /// The way the drag in progress is turning the cube, or null before the
  /// finger has moved far enough to lock to an axis.
  FlipDirection? get dragDirection => _turn.direction;

  /// How far the drag in progress has turned the cube toward
  /// [dragDirection], as a fraction of a quarter-turn: 0 at rest, capped at 1
  /// while dragging. During the snap it springs a little past its target.
  double get dragProgress => _turn.progress;

  /// Whether the cube takes swipes: false while it snaps and squashes.
  bool get acceptsInput => _phase == _Phase.idle;

  /// How much to scale the cube's width and height: 1 at rest; while it
  /// lands it squashes along the flip and stretches across it.
  ({double x, double y}) get squashScale {
    if (_phase != _Phase.squashing) return (x: 1, y: 1);
    final amount = math.sin(_controller.value * math.pi) * _motion.squash;
    return _landedAxis == FlipAxis.horizontal
        ? (x: 1 - amount, y: 1 + amount)
        : (x: 1 + amount, y: 1 - amount);
  }

  /// A finger touched down on a cube of edge [cubeSize] logical px. Ignored,
  /// along with the rest of that drag, while the cube is snapping.
  void dragStart({required double cubeSize}) {
    if (!acceptsInput) return;
    _dragging = true;
    _cubeSize = cubeSize;
    _travel = Offset.zero;
    _axis = null;
    _setTurn(CubeGestureRules.rest);
  }

  /// The finger moved by [delta] logical px (y grows downward).
  ///
  /// Once the finger has moved [CubeGestureRules.directionLockDistance] from
  /// where it touched down, the drag locks to the dominant axis and the cube
  /// turns with the finger along it; movement across that axis is ignored.
  void dragUpdate(Offset delta) {
    if (!_dragging) return;
    _travel += delta;
    _axis ??= CubeGestureRules.lockAxis(_travel);
    _setTurn(CubeGestureRules.turnFor(_axis, _travel, cubeSize: _cubeSize));
  }

  /// The finger lifted, moving at [velocity] logical px per second: flips
  /// if the drag passed [CubeGestureRules.flipProgress] or was flung toward
  /// its direction, otherwise springs back to rest.
  void dragEnd(Offset velocity) {
    if (!_dragging) return;
    _dragging = false;
    final turn = _turn;
    final axis = _axis;
    _axis = null;
    final direction = turn.direction;
    if (axis == null || direction == null) {
      _setTurn(CubeGestureRules.rest);
      return;
    }
    final speed = direction.towards(CubeGestureRules.alongAxis(axis, velocity));
    final flips = CubeGestureRules.shouldFlip(
      progress: turn.progress,
      velocity: speed,
    );
    unawaited(
      _snap(
        direction,
        from: turn.progress,
        to: flips ? 1 : 0,
        velocity: CubeGestureRules.snapVelocity(speed, cubeSize: _cubeSize),
      ),
    );
  }

  /// The drag was taken over by another gesture or the system: the cube
  /// returns to rest without flipping.
  void dragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _axis = null;
    _setTurn(CubeGestureRules.rest);
  }

  /// Snaps the cube a quarter-turn in [direction] and lands on the new face,
  /// as a released swipe would. Ignored while the cube is snapping.
  void flip(FlipDirection direction) {
    if (!acceptsInput || _dragging) return;
    unawaited(_snap(direction, from: 0, to: 1));
  }

  /// The running face was tapped: pauses a running session, or resumes a
  /// paused one with the time it had left. Does nothing otherwise.
  void togglePause() {
    switch (_timer) {
      case TimerRunning(:final session):
        _pause(session);
      case TimerPaused(:final session):
        _resume(session);
      case TimerIdle() || TimerArming() || TimerFinished():
        return;
    }
  }

  /// Pauses [session], holding the time it has left on the [Clock].
  void _pause(Session session) {
    final now = _clock.now();
    _setTimer(TimerPaused(session.pauseAt(now)), now: now);
  }

  /// Resumes [session], ending once its held time has run from now.
  void _resume(Session session) {
    final now = _clock.now();
    _setTimer(TimerRunning(session.resumeAt(now)), now: now);
  }

  /// Springs the turn toward [direction] from [from] to [to] (0 rest, 1 the
  /// next face) starting at [velocity] quarter-turns per second; on reaching
  /// the next face, lands and squashes.
  Future<void> _snap(
    FlipDirection direction, {
    required double from,
    required double to,
    double velocity = 0,
  }) async {
    _phase = _Phase.snapping;
    _snapDirection = direction;
    try {
      _controller.value = from;
      await _controller
          .animateWith(_motion.snap(from: from, to: to, velocity: velocity))
          .orCancel;
      if (to == 0) return;
      _land(direction);
      _phase = _Phase.squashing;
      _controller.value = 0;
      await _controller.animateTo(1, duration: _motion.squashDuration).orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (!_disposed) {
        _phase = _Phase.idle;
        _setTurn(CubeGestureRules.rest);
        notifyListeners();
      }
    }
  }

  void _onTick() {
    switch (_phase) {
      case _Phase.snapping:
        _setTurn((direction: _snapDirection, progress: _controller.value));
      case _Phase.squashing:
        notifyListeners();
      case _Phase.idle:
        break;
    }
  }

  /// Commits the flip in [direction]: the new face is active and upright.
  void _land(FlipDirection direction) {
    _orientation = _orientation.flip(direction);
    _landedAxis = direction.axis;
    _turn = CubeGestureRules.rest;
    notifyListeners();
    _landed.add(activeFace);
    unawaited(_haptics.lightTick());
    _armActiveFace();
  }

  /// Arms the face the cube just landed on, cancelling any arm on the face
  /// it left and stopping any session there; landing on the Clock face
  /// arms nothing.
  void _armActiveFace() {
    // Catch up first, so a session that ran out finishes rather than stops.
    _syncTimer();
    final now = _clock.now();
    switch (_timer) {
      case TimerRunning(:final session) || TimerPaused(:final session):
        _stop(session);
      case TimerIdle() || TimerArming() || TimerFinished():
        break;
    }
    final face = faceIn(activeFace);
    _setTimer(
      face == null ? const TimerIdle() : TimerArming(face: face, since: now),
      now: now,
    );
  }

  /// Stops [session] before its end, as incomplete ([stopped]), and
  /// cancels its notification.
  void _stop(Session session) {
    _stopped.add(session);
    unawaited(_notifications.cancelSessionEnd());
  }

  /// The app moved to lifecycle [state].
  ///
  /// Any state but [AppLifecycleState.resumed] puts the view model in the
  /// background: the timer ticker stops, so nothing runs in the user's
  /// pocket. On resume the timer is recomputed from the [Clock], finishing
  /// a session whose end passed while away, and the ticker restarts if the
  /// timer is still live.
  void appLifecycleChanged(AppLifecycleState state) {
    final background = state != AppLifecycleState.resumed;
    if (background == _inBackground) return;
    _inBackground = background;
    if (background) {
      _timerTicker.stop();
    } else {
      // A session that ran out while away has already been notified.
      _syncTimer(alert: false);
      _updateTicker();
    }
  }

  /// Moves [timer] on to wherever the [Clock] says it is now: an arm that
  /// has run its course starts its session, and a session past its end
  /// finishes. Then brings [ringLit] and [remaining] up to date. A session
  /// that finishes chimes and vibrates unless [alert] is false.
  void _syncTimer({bool alert = true}) {
    final now = _clock.now();
    var next = _timer;
    if (next is TimerArming && next.isCompleteAt(now)) {
      next = TimerRunning(next.start());
    }
    if (next is TimerRunning && next.session.isOverAt(now)) {
      next = TimerFinished(next.session);
    }
    if (next != _timer) {
      _setTimer(next, now: now, alert: alert);
    } else {
      _showTimer(now);
    }
  }

  void _setTimer(TimerState state, {DateTime? now, bool alert = true}) {
    final previous = _timer;
    _timer = state;
    _showTimer(now ?? _clock.now());
    _updateTicker();
    notifyListeners();
    _alertOn(previous, state, alert: alert);
  }

  /// Keeps the session-end notification in step with a change of [timer]
  /// from [previous] to [next], and, if [alert], chimes and vibrates for a
  /// session that just finished.
  void _alertOn(TimerState previous, TimerState next, {required bool alert}) {
    switch ((previous, next)) {
      case (TimerArming() || TimerPaused(), TimerRunning(:final session)):
        unawaited(_scheduleEnd(session));
      case (TimerRunning(), TimerPaused()):
        unawaited(_notifications.cancelSessionEnd());
      case (TimerRunning(), TimerFinished(:final session)) when alert:
        // The chime takes over from the notification due now.
        unawaited(_notifications.cancelSessionEnd());
        unawaited(_alerts.playChime());
        unawaited(_alerts.vibrate(VibrationPattern.endOf(session.face.kind)));
      default:
        break;
    }
  }

  /// Runs the timer ticker only while [timer] is live and the app is in
  /// the foreground.
  void _updateTicker() {
    final live =
        !_inBackground && (_timer is TimerArming || _timer is TimerRunning);
    if (live && !_timerTicker.isActive) {
      _timerTicker.start();
    } else if (!live && _timerTicker.isActive) {
      _timerTicker.stop();
    }
  }

  /// Schedules the notification for the end of [session], first asking
  /// for permission if this is the first session to start. Schedules
  /// nothing if the session stopped or paused while the user answered.
  Future<void> _scheduleEnd(Session session) async {
    if (!_permissionAsked) {
      _permissionAsked = true;
      await _notifications.requestPermission();
      final current = _timer;
      if (_disposed || current is! TimerRunning || current.session != session) {
        return;
      }
    }
    await _notifications.scheduleSessionEnd(session);
  }

  /// Updates [ringLit] and [remaining] for [timer] at [now].
  void _showTimer(DateTime now) {
    final (lit, shown) = switch (_timer) {
      TimerIdle() => (0.0, Duration.zero),
      final TimerArming arming => (
        arming.progressAt(now),
        Duration(minutes: arming.face.minutes),
      ),
      TimerRunning(:final session) || TimerPaused(:final session) => (
        session.remainingAt(now).inMicroseconds / session.total.inMicroseconds,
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

  void _setTurn(CubeTurn turn) {
    if (turn == _turn) return;
    _turn = turn;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.dispose();
    _timerTicker.dispose();
    _ringLit.dispose();
    _remaining.dispose();
    unawaited(_landed.close());
    unawaited(_stopped.close());
    super.dispose();
  }

  Future<void> _loadFaces() async {
    final faces = await _facesRepository.loadFaces();
    if (_disposed) return;
    _faces = Face.bySlot(faces);
    notifyListeners();
  }
}

enum _Phase { idle, snapping, squashing }

/// Ticks the view model's animation from the scheduler. The view model has
/// no widget, so its ticker is not muted by `TickerMode`.
final class _Vsync implements TickerProvider {
  const new();

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}
