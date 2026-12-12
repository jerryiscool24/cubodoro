import 'dart:async';
import 'dart:math' as math;

import 'package:cubodoro/data/repositories/daily_stats_repository.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/daily_goal.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/cube_drag.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';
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
/// Landing on a duration face arms it, and flipping away from a timed face
/// stops it: the timer itself ([timer], [ringLit], [remaining], [stopped])
/// lives in a [TimerController] this view model owns and forwards.
///
/// Each focus session that runs to its end counts as one of today's
/// rounds ([roundsToday]) in the [DailyStatsRepository].
class CubeViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading the faces.
  new({
    required this._facesRepository,
    required this._haptics,
    required Clock clock,
    required Notifications notifications,
    required Alerts alerts,
    required this._settingsRepository,
    required this._dailyStatsRepository,
    this._motion = CubeMotion.standard,
  }) : _clock = clock,
       _timer = TimerController(
         clock: clock,
         notifications: notifications,
         alerts: alerts,
       ) {
    _controller = AnimationController.unbounded(vsync: const _Vsync())
      ..addListener(_onTick);
    _timer.addListener(_onTimerChanged);
    unawaited(_loadFaces());
    unawaited(_loadSettings());
    unawaited(_loadRoundsToday());
  }

  final FacesRepository _facesRepository;
  final Haptics _haptics;
  final CubeMotion _motion;
  final TimerController _timer;
  final SettingsRepository _settingsRepository;
  final DailyStatsRepository _dailyStatsRepository;
  final Clock _clock;
  final _landed = StreamController<FaceSlot>.broadcast();

  /// Drives the snap (turn progress) and then the squash (0 to 1).
  late final AnimationController _controller;

  CubeOrientation _orientation = CubeOrientation.initial;
  Map<FaceSlot, Face> _faces = Face.bySlot(Face.defaults);
  CubeTurn _turn = CubeGestureRules.rest;

  /// The drag in progress, or null when no finger is turning the cube.
  CubeDrag? _drag;
  _Phase _phase = _Phase.idle;
  FlipDirection? _snapDirection;
  FlipAxis? _landedAxis;
  bool _disposed = false;

  /// Focus rounds completed on [_roundsDay], as last read or recorded.
  int _rounds = 0;
  DateTime? _roundsDay;

  /// The last finished session counted, so each counts once.
  TimerFinished? _countedFinish;

  /// The face whose editor is open (#21).
  FaceSlot? _editing;

  /// Whether the edited face was arming when its editor opened.
  bool _rearmAfterEdit = false;

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _orientation;

  /// The face toward the viewer: the selected face.
  FaceSlot get activeFace => _orientation.activeFace;

  /// The duration face in [slot], or null for the Clock face.
  Face? faceIn(FaceSlot slot) => _faces[slot];

  /// Clockwise quarter-turns that make [slot]'s content read upright.
  int uprightQuarterTurns(FaceSlot slot) =>
      _orientation.uprightQuarterTurns(slot);

  /// Where the timer is ([TimerController.state]).
  TimerState get timer => _timer.state;

  /// How much of the timed face's ring is lit ([TimerController.ringLit]).
  ValueListenable<double> get ringLit => _timer.ringLit;

  /// The time to show on the timed face ([TimerController.remaining]).
  ValueListenable<Duration> get remaining => _timer.remaining;

  /// Focus rounds completed today: 0 until any are, and again from local
  /// midnight.
  int get roundsToday {
    final day = _roundsDay;
    final now = _clock.now();
    final today =
        day != null &&
        day.year == now.year &&
        day.month == now.month &&
        day.day == now.day;
    return today ? _rounds : 0;
  }

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _landed.stream;

  /// Fires with each session stopped as incomplete when the cube landed on
  /// another face ([TimerController.stopped]).
  Stream<Session> get stopped => _timer.stopped;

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
  ///
  /// Cancels an arm at once, so a swipe that lands after the arm would have
  /// ended does not start a session on the face it leaves.
  void dragStart({required double cubeSize}) {
    if (!acceptsInput || _editing != null) return;
    _timer.cancelArm();
    _drag = CubeDrag(cubeSize: cubeSize);
    _setTurn(CubeGestureRules.rest);
  }

  /// The finger moved by [delta] logical px (y grows downward).
  ///
  /// Once the finger has moved [CubeGestureRules.directionLockDistance] from
  /// where it touched down, the drag locks to the dominant axis and the cube
  /// turns with the finger along it; movement across that axis is ignored.
  void dragUpdate(Offset delta) {
    if (_drag case final drag?) _setTurn(drag.moveBy(delta));
  }

  /// The finger lifted, moving at [velocity] logical px per second: flips
  /// if the drag passed [CubeGestureRules.flipProgress] or was flung toward
  /// its direction, otherwise springs back to rest.
  void dragEnd(Offset velocity) {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    final turn = _turn;
    final axis = drag.axis;
    final direction = turn.direction;
    if (axis == null || direction == null) {
      _setTurn(CubeGestureRules.rest);
      _timer.restoreArm();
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
        velocity: CubeGestureRules.snapVelocity(speed, cubeSize: drag.cubeSize),
      ),
    );
  }

  /// The drag was taken over by another gesture or the system: the cube
  /// returns to rest without flipping.
  void dragCancel() {
    if (_drag == null) return;
    _drag = null;
    _setTurn(CubeGestureRules.rest);
    _timer.restoreArm();
  }

  /// Snaps the cube a quarter-turn in [direction] and lands on the new face,
  /// as a released swipe would. Ignored while the cube is snapping.
  void flip(FlipDirection direction) {
    if (!acceptsInput || _drag != null || _editing != null) return;
    _timer.cancelArm();
    unawaited(_snap(direction, from: 0, to: 1));
  }

  /// The running face was tapped: pauses a running session, or resumes a
  /// paused one with the time it had left. Does nothing otherwise.
  void togglePause() => _timer.togglePause();

  // Face editing (#21).

  /// The duration face whose editor is open, or null when none is.
  FaceSlot? get editing => _editing;

  /// Whether a long-press would open the active face's editor: it is a
  /// duration face, the cube is at rest, and no session is running or
  /// paused on it.
  bool get canEdit =>
      acceptsInput &&
      _drag == null &&
      _editing == null &&
      faceIn(activeFace) != null &&
      _timer.state is! TimerRunning &&
      _timer.state is! TimerPaused;

  /// The cube was long-pressed: opens the active face's editor if
  /// [canEdit], leaving the face idle while it is edited (an arm is
  /// cancelled, a finished session cleared). Does nothing otherwise, as on
  /// the Clock face, where it asks for the settings sheet instead
  /// ([settingsRequested]).
  void longPress() {
    if (canOpenSettings) return _settingsRequested.add(null);
    if (!canEdit) return;
    _rearmAfterEdit = _timer.state is TimerArming;
    _timer.arm(null);
    _editing = activeFace;
    notifyListeners();
  }

  /// The editor closed, with the face it [saved] or null if cancelled.
  ///
  /// The cube shows the saved face. A face that was arming when the editor
  /// opened arms afresh, as if the cube had just landed on it.
  void finishEditing([Face? saved]) {
    final slot = _editing;
    if (slot == null) return;
    if (saved != null && saved.slot == slot) {
      _faces = {..._faces, slot: saved};
    }
    _editing = null;
    notifyListeners();
    if (_rearmAfterEdit) _timer.arm(faceIn(slot));
    _rearmAfterEdit = false;
  }

  /// The app moved to lifecycle [state]: the timer stops ticking in the
  /// background and catches up with the clock on resume.
  void appLifecycleChanged(AppLifecycleState state) =>
      _timer.appLifecycleChanged(state);

  /// Springs the turn toward [direction] from [from] to [to] (0 rest, 1 the
  /// next face) starting at [velocity] quarter-turns per second; on reaching
  /// the next face, lands and squashes.
  ///
  /// A [passing] turn, one on the way through to another face, only moves
  /// the cube on: it neither lands nor squashes.
  Future<void> _snap(
    FlipDirection direction, {
    required double from,
    required double to,
    double velocity = 0,
    bool passing = false,
  }) async {
    _phase = _Phase.snapping;
    _snapDirection = direction;
    try {
      _controller.value = from;
      await _controller
          .animateWith(_motion.snap(from: from, to: to, velocity: velocity))
          .orCancel;
      if (to == 0) {
        _timer.restoreArm();
        return;
      }
      if (passing) {
        _orientation = _orientation.flip(direction);
        return;
      }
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

  /// Commits the flip in [direction]: the new face is active, upright and
  /// armed.
  void _land(FlipDirection direction) {
    _orientation = _orientation.flip(direction);
    _landedAxis = direction.axis;
    _turn = CubeGestureRules.rest;
    notifyListeners();
    _landed.add(activeFace);
    unawaited(_haptics.lightTick());
    // Arms the face landed on, stopping whatever was timed on the last.
    _timer.arm(faceIn(activeFace));
  }

  void _onTimerChanged() {
    _countFocusRound();
    _driveAutoCycle();
    notifyListeners();
  }

  /// Counts the session that just finished as one of today's rounds, if it
  /// timed a focus face.
  void _countFocusRound() {
    final state = _timer.state;
    if (state is! TimerFinished || state == _countedFinish) return;
    _countedFinish = state;
    if (state.session.face.kind != FaceKind.focus) return;
    unawaited(_recordFocusRound());
  }

  Future<void> _recordFocusRound() async {
    final rounds = await _dailyStatsRepository.recordFocusRound();
    _setRounds(rounds);
  }

  Future<void> _loadRoundsToday() async {
    final rounds = await _dailyStatsRepository.loadRoundsToday();
    _setRounds(rounds);
  }

  void _setRounds(int rounds) {
    if (_disposed) return;
    _rounds = rounds;
    _roundsDay = _clock.now();
    notifyListeners();
  }

  void _setTurn(CubeTurn turn) {
    if (turn == _turn) return;
    _turn = turn;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.dispose();
    _timer.dispose();
    unawaited(_landed.close());
    unawaited(_settingsRequested.close());
    super.dispose();
  }

  Future<void> _loadFaces() async {
    final faces = await _facesRepository.loadFaces();
    if (_disposed) return;
    _faces = Face.bySlot(faces);
    notifyListeners();
  }

  // Auto cycle (#19): a finished focus session rolls the cube to a break.

  /// Focus rounds that finish before a long break.
  static const roundsPerLongBreak = 4;

  bool _autoCycle = true;
  TimerState _seenTimer = const TimerIdle();

  /// Focus rounds completed since the last long break, today.
  int _cycleRounds = 0;

  /// The local day [_cycleRounds] counts, or null before the first round.
  DateTime? _cycleRoundsDay;

  /// Whether a finished focus session rolls the cube to a break face.
  bool get autoCycle => _autoCycle;

  /// Turns auto cycle on or off, and stores the choice.
  Future<void> setAutoCycle(bool on) async {
    _autoCycle = on;
    notifyListeners();
    await _settingsRepository.saveAutoCycle(on);
  }

  Future<void> _loadSettings() async {
    final autoCycle = await _settingsRepository.loadAutoCycle();
    final dailyGoal = await _settingsRepository.loadDailyGoal();
    if (_disposed) return;
    _autoCycle = autoCycle;
    _dailyGoal = dailyGoal;
    notifyListeners();
  }

  void _driveAutoCycle() {
    final previous = _seenTimer;
    _seenTimer = _timer.state;
    if (_seenTimer case TimerFinished(:final face)
        when previous != _seenTimer && face.kind == FaceKind.focus) {
      _onFocusFinished();
    }
  }

  /// Counts the round and rolls to the short break face, or to the long one
  /// after every [roundsPerLongBreak]th round. The count starts afresh at
  /// local midnight and after a long break.
  void _onFocusFinished() {
    if (!_autoCycle) return;
    final now = _clock.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_cycleRoundsDay != today) _cycleRounds = 0;
    _cycleRoundsDay = today;
    _cycleRounds++;
    final long = _cycleRounds >= roundsPerLongBreak;
    if (long) _cycleRounds = 0;
    final target = _breakFace(longest: long);
    if (target != null) unawaited(_rollTo(target.slot));
  }

  /// The break-kind face with the longest (or shortest) duration, or null
  /// if there is no break face.
  Face? _breakFace({required bool longest}) {
    final breaks = _faces.values.where((f) => f.kind == FaceKind.breakTime);
    if (breaks.isEmpty) return null;
    return breaks.reduce(
      (best, face) =>
          (longest ? face.minutes > best.minutes : face.minutes < best.minutes)
          ? face
          : best,
    );
  }

  /// Rolls the cube by itself until [slot] is in front, with the same
  /// animation as a manual flip; only the final turn lands. Gives up if
  /// the cube is moving or a finger is on it.
  Future<void> _rollTo(FaceSlot slot) async {
    final flips = _orientation.flipsToFront(slot);
    for (final (i, direction) in flips.indexed) {
      if (_disposed || !acceptsInput || _drag != null) return;
      await _snap(direction, from: 0, to: 1, passing: i < flips.length - 1);
    }
  }

  // Settings (#22): a long-press on the Clock face opens the settings sheet.

  final _settingsRequested = StreamController<void>.broadcast();

  /// Fires each time a long-press asks for the settings sheet.
  Stream<void> get settingsRequested => _settingsRequested.stream;

  /// Whether a long-press would ask for the settings sheet: the Clock face
  /// is in front and the cube is at rest.
  bool get canOpenSettings =>
      acceptsInput &&
      _drag == null &&
      _editing == null &&
      activeFace == FaceSlot.clock;

  int _dailyGoal = DailyGoal.standard;

  /// How many focus rounds the user aims for each day.
  int get dailyGoal => _dailyGoal;

  /// Whether [dailyGoal] can go a round lower: it is above [DailyGoal.min].
  bool get canLowerDailyGoal => _dailyGoal > DailyGoal.min;

  /// Whether [dailyGoal] can go a round higher: it is below [DailyGoal.max].
  bool get canRaiseDailyGoal => _dailyGoal < DailyGoal.max;

  /// Sets the daily goal, from [DailyGoal.min] to [DailyGoal.max]; it
  /// applies at once and is stored. Throws an [ArgumentError] for a goal
  /// out of range, changing nothing.
  Future<void> setDailyGoal(int goal) {
    // Throws for a goal out of range before anything changes.
    final saving = _settingsRepository.saveDailyGoal(goal);
    _dailyGoal = goal;
    notifyListeners();
    return saving;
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
