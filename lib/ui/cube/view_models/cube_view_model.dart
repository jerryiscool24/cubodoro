import 'dart:async';
import 'dart:ui' show AppLifecycleState, Offset;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/check_in.dart';
import 'package:cubodoro/domain/models/check_in_answer.dart';
import 'package:cubodoro/domain/models/daily_goal.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/plan_progress.dart';
import 'package:cubodoro/domain/models/plan_session.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/check_in/view_models/check_in_view_model.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/auto_cycle.dart';
import 'package:cubodoro/ui/cube/view_models/cube_faces.dart';
import 'package:cubodoro/ui/cube/view_models/cube_turner.dart';
import 'package:cubodoro/ui/cube/view_models/daily_progress.dart';
import 'package:cubodoro/ui/cube/view_models/session_endings.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';
import 'package:flutter/foundation.dart';

/// The hub of the cube screen: the only thing the cube widgets talk to.
///
/// Combines the faces with the cube maths. The active face is always
/// derived from [orientation], never stored. It decides what landings and
/// long-presses mean; collaborators it owns and forwards do the rest:
///
/// - [CubeFaces] holds the faces from [FacesRepository] ([faceIn]) and
///   which one's editor is open ([editing]);
/// - a [CubeTurner] turns the cube with a finger and between faces
///   ([orientation], [dragDirection], [dragProgress], [squashScale],
///   [landed]) and hops it when a session finishes ([hopHeight],
///   [finishProgress]); input is ignored while it moves ([acceptsInput]);
/// - a [TimerController] times the face landed on ([timer], [ringLit],
///   [remaining], [stopped]); flipping away from a timed face stops it;
/// - a [DailyProgress] counts each focus session that runs to its end as
///   one of today's rounds ([roundsToday]) against the [dailyGoal], which
///   follows today's plan, and names the [currentTask] and its
///   [planSession];
/// - an [AutoCycle] picks the break face a finished focus session rolls
///   the cube to ([autoCycle]), once the finish's hop is over;
/// - a [CheckInViewModel] holds the [checkIn] a finished session asks
///   about the current task, and times it out;
/// - [SessionEndings] logs each session that ends, then hops, checks in
///   and rolls.
class CubeViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading the faces and settings,
  /// loading them again each time [dataReplaced] fires (after an import).
  /// Today's plan is read from [planRepository] (none means nothing is ever
  /// planned) and read again each time [planChanged] fires. A check-in
  /// answered Done marks its task done through [taskRepository].
  new({
    required FacesRepository facesRepository,
    required Haptics haptics,
    required Clock clock,
    required Notifications notifications,
    required Alerts alerts,
    required SettingsRepository settingsRepository,
    required SessionRepository sessionRepository,
    PlanRepository? planRepository,
    TaskRepository? taskRepository,
    Stream<void>? planChanged,
    CubeMotion motion = CubeMotion.standard,
    Stream<void>? dataReplaced,
  }) : _timer = TimerController(
         clock: clock,
         notifications: notifications,
         alerts: alerts,
       ),
       _progress = DailyProgress(
         sessionRepository: sessionRepository,
         settingsRepository: settingsRepository,
         clock: clock,
         planRepository: planRepository,
         planChanged: planChanged,
       ),
       _autoCycle = AutoCycle(
         settingsRepository: settingsRepository,
         clock: clock,
       ),
       _checkIn = CheckInViewModel(clock: clock) {
    _faces = CubeFaces(facesRepository: facesRepository, timer: _timer);
    _turner = CubeTurner(
      haptics: haptics,
      motion: motion,
      onLand: (slot) => _timer.arm(faceIn(slot)),
      onReturn: _timer.restoreArm,
    )..addListener(notifyListeners);
    _endings = SessionEndings(
      timer: _timer,
      progress: _progress,
      autoCycle: _autoCycle,
      faces: _faces,
      turner: _turner,
      clock: clock,
      checkIn: _checkIn,
      tasks: taskRepository,
    );
    _faces.addListener(notifyListeners);
    _timer.addListener(notifyListeners);
    _progress.addListener(notifyListeners);
    _autoCycle.addListener(notifyListeners);
    _checkIn.addListener(notifyListeners);
    _reloading = dataReplaced?.listen((_) => _reload());
  }

  late final CubeFaces _faces;
  late final CubeTurner _turner;
  final TimerController _timer;
  final DailyProgress _progress;
  final AutoCycle _autoCycle;
  final CheckInViewModel _checkIn;
  late final SessionEndings _endings;
  late final StreamSubscription<void>? _reloading;
  final _settingsRequested = StreamController<void>.broadcast();

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _turner.orientation;

  /// How the cube moves ([CubeMotion]): [CubeMotion.reduced] when the
  /// device asks for reduced motion. Flips, auto-rolls and finishes from
  /// now on use it.
  CubeMotion get motion => _turner.motion;
  set motion(CubeMotion motion) => _turner.motion = motion;

  /// The face toward the viewer: the selected face.
  FaceSlot get activeFace => orientation.activeFace;

  /// The duration face in [slot], or null for the Clock face.
  Face? faceIn(FaceSlot slot) => _faces.faceIn(slot);

  /// Clockwise quarter-turns that make [slot]'s content read upright.
  int uprightQuarterTurns(FaceSlot slot) =>
      orientation.uprightQuarterTurns(slot);

  /// Where the timer is ([TimerController.state]).
  TimerState get timer => _timer.state;

  /// How much of the timed face's ring is lit ([TimerController.ringLit]).
  ValueListenable<double> get ringLit => _timer.ringLit;

  /// The time to show on the timed face ([TimerController.remaining]).
  ValueListenable<Duration> get remaining => _timer.remaining;

  /// Focus rounds completed today ([DailyProgress.roundsToday]).
  int get roundsToday => _progress.roundsToday;

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _turner.landed;

  /// Fires with each session stopped as incomplete when the cube landed on
  /// another face ([TimerController.stopped]).
  Stream<Session> get stopped => _timer.stopped;

  /// The way the drag in progress is turning the cube, or null before the
  /// finger has moved far enough to lock to an axis.
  FlipDirection? get dragDirection => _turner.turn.direction;

  /// How far the drag in progress has turned the cube toward
  /// [dragDirection], as a fraction of a quarter-turn: 0 at rest, capped at 1
  /// while dragging. During the snap it springs a little past its target.
  double get dragProgress => _turner.turn.progress;

  /// Whether the cube takes swipes: false while it snaps and squashes.
  bool get acceptsInput => !_turner.isMoving;

  /// How much to scale the cube's width and height
  /// ([CubeTurner.squashScale]).
  ({double x, double y}) get squashScale => _turner.squashScale;

  /// How far the cube is lifted by a finish's hop, as a fraction of its
  /// edge ([CubeTurner.hopHeight]).
  double get hopHeight => _turner.hopHeight;

  /// How far through the finish of the last session the cube is, 0 to 1:
  /// the finished face's ring bursts and refills as it rises. 1 once the
  /// finish is over. Changes every frame of a finish.
  ValueListenable<double> get finishProgress => _turner.finishProgress;

  /// Whether the cube is at rest with no finger on it and no editor open.
  bool get _idle => _turner.isIdle && editing == null;

  /// A finger touched down on a cube of edge [cubeSize] logical px. Ignored,
  /// along with the rest of that drag, while the cube is snapping.
  ///
  /// Cancels an arm at once, so a swipe that lands after the arm would have
  /// ended does not start a session on the face it leaves.
  void dragStart({required double cubeSize}) {
    if (editing != null || !_turner.startDrag(cubeSize: cubeSize)) return;
    _timer.cancelArm();
  }

  /// The finger moved by [delta] logical px (y grows downward); the cube
  /// turns with it along one axis ([CubeTurner.dragBy]).
  void dragUpdate(Offset delta) => _turner.dragBy(delta);

  /// The finger lifted, moving at [velocity] logical px per second: flips
  /// or springs back to rest ([CubeTurner.endDrag]).
  void dragEnd(Offset velocity) => _turner.endDrag(velocity);

  /// The drag was taken over by another gesture or the system: the cube
  /// returns to rest without flipping.
  void dragCancel() => _turner.cancelDrag();

  /// Snaps the cube a quarter-turn in [direction] and lands on the new face,
  /// as a released swipe would. Ignored while the cube is snapping.
  void flip(FlipDirection direction) {
    if (!_idle) return;
    _timer.cancelArm();
    unawaited(_turner.flip(direction));
  }

  /// The running face was tapped: pauses a running session, or resumes a
  /// paused one with the time it had left. Does nothing otherwise.
  void togglePause() => _timer.togglePause();

  /// The app moved to lifecycle [state]: the timer stops ticking in the
  /// background and catches up with the clock on resume.
  void appLifecycleChanged(AppLifecycleState state) =>
      _timer.appLifecycleChanged(state);

  /// Loads the faces, today's rounds, the goal and auto cycle again, as
  /// after an import replaced them.
  void _reload() {
    unawaited(_faces.reload());
    unawaited(_progress.reload());
    unawaited(_autoCycle.reload());
  }

  // Long-press: face editing (#21) and the settings sheet (#22).

  /// The duration face whose editor is open, or null when none is.
  FaceSlot? get editing => _faces.editing;

  /// Whether a long-press would open the active face's editor: it is a
  /// duration face, the cube is at rest, and no session is running or
  /// paused on it.
  bool get canEdit =>
      _idle &&
      faceIn(activeFace) != null &&
      _timer.state is! TimerRunning &&
      _timer.state is! TimerPaused;

  /// Whether the Clock face is in front and the cube is at rest, so no
  /// session runs: a long-press asks for the settings sheet, and the Plan
  /// button shows.
  bool get canOpenSettings => _idle && activeFace == FaceSlot.clock;

  /// Fires each time a long-press asks for the settings sheet.
  Stream<void> get settingsRequested => _settingsRequested.stream;

  /// The cube was long-pressed: on the Clock face asks for the settings
  /// sheet ([canOpenSettings]); on a duration face opens its editor
  /// ([canEdit], [CubeFaces.startEditing]). Does nothing otherwise.
  void longPress() {
    if (canOpenSettings) {
      _settingsRequested.add(null);
    } else if (canEdit) {
      _faces.startEditing(activeFace);
    }
  }

  /// The editor closed, with the face it [saved] or null if cancelled
  /// ([CubeFaces.finishEditing]): the cube shows the saved face.
  void finishEditing([Face? saved]) => _faces.finishEditing(saved);

  /// Whether a finished focus session rolls the cube to a break face.
  bool get autoCycle => _autoCycle.isOn;

  /// Turns auto cycle on or off, and stores the choice.
  Future<void> setAutoCycle(bool on) => _autoCycle.setOn(on);

  /// How many focus rounds the user aims for today: the sum of today's
  /// plan's estimates, or [fixedDailyGoal] with nothing planned.
  int get dailyGoal => _progress.goal;

  /// The task focus rounds count toward: the first open task of today's
  /// plan ([PlanProgress.currentTask]); null with nothing planned or every
  /// task done.
  Task? get currentTask => _progress.currentTask;

  /// Which session of the [currentTask] the next or running focus round
  /// is ([PlanProgress.session]); null with no current
  /// task.
  PlanSession? get planSession => _progress.session;

  /// The check-in waiting for an answer, or null when none is: a focus
  /// session that ran to its end with a current task asks
  /// `Done with [task]?` and holds the roll to the break until
  /// [answerCheckIn] or its [CheckIn.deadline]; a break that ran to its
  /// end asks `Back to [task]?`.
  CheckIn? get checkIn => _checkIn.pending;

  /// Answers the pending [checkIn] ([CheckInViewModel.answer]); nothing
  /// happens when none is pending.
  void answerCheckIn(CheckInAnswer answer) => _checkIn.answer(answer);

  /// The daily goal set in settings, used when nothing is planned.
  int get fixedDailyGoal => _progress.fixedGoal;

  /// Whether [fixedDailyGoal] can go a round lower: it is above
  /// [DailyGoal.min].
  bool get canLowerDailyGoal => fixedDailyGoal > DailyGoal.min;

  /// Whether [fixedDailyGoal] can go a round higher: it is below
  /// [DailyGoal.max].
  bool get canRaiseDailyGoal => fixedDailyGoal < DailyGoal.max;

  /// Sets the fixed daily goal ([DailyProgress.setGoal]); it applies at
  /// once and is stored.
  Future<void> setDailyGoal(int goal) => _progress.setGoal(goal);

  @override
  void dispose() {
    _endings.dispose();
    _turner.dispose();
    _faces.dispose();
    unawaited(_reloading?.cancel());
    _timer.dispose();
    _progress.dispose();
    _autoCycle.dispose();
    _checkIn.dispose();
    unawaited(_settingsRequested.close());
    super.dispose();
  }
}
