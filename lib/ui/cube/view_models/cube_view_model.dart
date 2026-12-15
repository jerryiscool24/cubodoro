import 'dart:async';
import 'dart:ui' show AppLifecycleState, Offset;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/noop_focus_lock.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/check_in/view_models/check_in_view_model.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/auto_cycle.dart';
import 'package:cubodoro/ui/cube/view_models/cube_faces.dart';
import 'package:cubodoro/ui/cube/view_models/cube_long_press.dart';
import 'package:cubodoro/ui/cube/view_models/cube_turner.dart';
import 'package:cubodoro/ui/cube/view_models/daily_progress.dart';
import 'package:cubodoro/ui/cube/view_models/locked_focus.dart';
import 'package:cubodoro/ui/cube/view_models/session_endings.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';
import 'package:flutter/foundation.dart';

/// The hub of the cube screen: the cube widgets reach everything through it.
///
/// Combines the faces with the cube maths. The active face is always
/// derived from [orientation], never stored. It decides what landings mean;
/// collaborators it owns, forwards or exposes do the rest:
///
/// - [CubeFaces] holds the faces and which one's editor is open;
/// - a [CubeTurner] turns the cube with a finger and between faces, and
///   hops it when a session finishes;
/// - a [TimerController] times the face landed on; flipping away from a
///   timed face stops it;
/// - a [DailyProgress] ([today]) counts today's rounds against the goal and
///   names the current task and its session;
/// - an [AutoCycle] picks the break face a finished focus session rolls to;
/// - a [CheckInViewModel] ([checkIn]) holds the question a finished
///   session asks about the current task;
/// - a [LockedFocus] ([lockedFocus]) blocks other apps during focus, if
///   the user turned that on, and then keeps a flip from ending the session;
/// - a [CubeLongPress] decides what a long-press means;
/// - [SessionEndings] logs each session that ends, then hops, checks in
///   and rolls, and asks for the recap once the plan's last task is done.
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
    FocusLockService focusLock = const NoopFocusLock(),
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
      onLand: _onLand,
      onReturn: _timer.restoreArm,
    )..addListener(notifyListeners);
    lockedFocus = LockedFocus(
      settings: settingsRepository,
      service: focusLock,
      timer: _timer,
      turner: _turner,
      faces: _faces,
      clock: clock,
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
    _longPress = CubeLongPress(turner: _turner, faces: _faces, timer: _timer);
    for (final part in [_faces, _timer, _progress, _autoCycle]) {
      part.addListener(notifyListeners);
    }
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
  late final CubeLongPress _longPress;

  /// Focus lock: its setting, the locked session and the hold that ends it.
  /// Changes to it notify this view model's listeners too.
  late final LockedFocus lockedFocus;

  /// A landing stops any session and arms the face, unless a locked session
  /// goes on ([LockedFocus.landOn]).
  void _onLand(FaceSlot slot) {
    if (!lockedFocus.landOn(slot)) _timer.arm(faceIn(slot));
  }

  /// Which way the cube currently rests.
  CubeOrientation get orientation => _turner.orientation;

  /// How the cube moves from now on: [CubeMotion.reduced] when the device
  /// asks for reduced motion.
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

  /// Fires with the active face each time the cube lands on a face.
  Stream<FaceSlot> get landed => _turner.landed;

  /// Fires with each session stopped early ([TimerController.stopped]).
  Stream<Session> get stopped => _timer.stopped;

  /// The way the drag is turning the cube, or null before it locks an axis.
  FlipDirection? get dragDirection => _turner.turn.direction;

  /// How far the cube is turned toward [dragDirection], in quarter-turns: 0
  /// at rest, at most 1 while dragging, a little past it during the snap.
  double get dragProgress => _turner.turn.progress;

  /// Whether the cube takes swipes: false while it snaps and squashes.
  bool get acceptsInput => !_turner.isMoving;

  /// How much to scale the cube ([CubeTurner.squashScale]).
  ({double x, double y}) get squashScale => _turner.squashScale;

  /// How far a finish's hop lifts the cube ([CubeTurner.hopHeight]).
  double get hopHeight => _turner.hopHeight;

  /// How far through the finish of the last session the cube is, 0 to 1
  /// ([CubeTurner.finishProgress]). Changes every frame of a finish.
  ValueListenable<double> get finishProgress => _turner.finishProgress;

  /// A finger touched down on a cube of edge [cubeSize] logical px. Ignored,
  /// along with the rest of that drag, while the cube is snapping.
  ///
  /// Cancels an arm at once, so a swipe that lands after the arm would have
  /// ended does not start a session on the face it leaves.
  void dragStart({required double cubeSize}) {
    lockedFocus.holdCancel();
    if (editing != null || !_turner.startDrag(cubeSize: cubeSize)) return;
    _timer.cancelArm();
  }

  /// The finger moved by [delta] ([CubeTurner.dragBy]).
  void dragUpdate(Offset delta) => _turner.dragBy(delta);

  /// The finger lifted, moving at [velocity] ([CubeTurner.endDrag]).
  void dragEnd(Offset velocity) => _turner.endDrag(velocity);

  /// The drag was taken over: the cube returns to rest without flipping.
  void dragCancel() => _turner.cancelDrag();

  /// Flips the cube in [direction]; ignored while the cube is snapping.
  void flip(FlipDirection direction) {
    if (!_longPress.isAtRest) return;
    lockedFocus.holdCancel();
    _timer.cancelArm();
    unawaited(_turner.flip(direction));
  }

  /// The running face was tapped: pauses a running session, or resumes a
  /// paused one. Does nothing otherwise, as with a locked session away.
  void togglePause() {
    if (!lockedFocus.isAway) _timer.togglePause();
  }

  /// The app moved to lifecycle [state].
  void appLifecycleChanged(AppLifecycleState state) {
    _timer.appLifecycleChanged(state);
    lockedFocus.appLifecycleChanged(state);
  }

  /// Loads everything again, as after an import. A session under way was the
  /// old data's, so it is dropped unlogged, which lifts its lock.
  void _reload() {
    _timer.discard();
    unawaited(lockedFocus.setting.reload());
    unawaited(_faces.reload());
    unawaited(_progress.reload());
    unawaited(_autoCycle.reload());
  }

  /// The duration face whose editor is open, or null when none is.
  FaceSlot? get editing => _faces.editing;

  /// Whether a long-press would edit the face ([CubeLongPress.canEdit]).
  bool get canEdit => _longPress.canEdit;

  /// Whether the Clock face is in front, at rest and with no session: a
  /// long-press opens settings, and the Plan and Recap buttons show.
  bool get isClockAtRest => _longPress.isClockAtRest;

  /// Fires each time a long-press asks for the settings sheet.
  Stream<void> get settingsRequested => _longPress.settingsRequested;

  /// Asks for the settings sheet ([CubeLongPress.openSettings]).
  void openSettings() => _longPress.openSettings();

  /// The cube was long-pressed ([CubeLongPress.longPress]).
  void longPress() => _longPress.longPress();

  /// The editor closed, with the face it [saved] or null if cancelled.
  void finishEditing([Face? saved]) => _faces.finishEditing(saved);

  /// Whether a finished focus session rolls the cube to a break face.
  bool get autoCycle => _autoCycle.isOn;

  /// Turns auto cycle on or off, and stores the choice.
  Future<void> setAutoCycle(bool on) => _autoCycle.setOn(on);

  /// Today's rounds, goals, current task and its session. Changes to it
  /// notify this view model's listeners too.
  DailyProgress get today => _progress;

  /// The check-in card's view model: what a finished session asks about the
  /// current task, holding the roll to the break until answered.
  CheckInViewModel get checkIn => _checkIn;

  /// Asks for the day's recap ([SessionEndings.planFinished]).
  Stream<void> get recapRequested => _endings.planFinished;

  @override
  void dispose() {
    lockedFocus.dispose();
    _endings.dispose();
    _turner.dispose();
    _faces.dispose();
    unawaited(_reloading?.cancel());
    _timer.dispose();
    _progress.dispose();
    _autoCycle.dispose();
    _checkIn.dispose();
    _longPress.dispose();
    super.dispose();
  }
}
