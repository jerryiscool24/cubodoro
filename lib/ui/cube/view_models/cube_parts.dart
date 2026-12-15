import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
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

/// The collaborators `CubeViewModel` owns, which says what each is for:
/// builds them, wires them to each other and disposes them together.
class CubeParts {
  /// Wires the parts up; they start loading what is stored at once. The
  /// [turner] moves with [_motion] and calls [_onLand] with each face it
  /// lands on.
  new({
    required this._facesRepository,
    required this._haptics,
    required this._clock,
    required this._notifications,
    required this._alerts,
    required this._settingsRepository,
    required this._sessionRepository,
    required this._focusLock,
    required this._planRepository,
    required this._taskRepository,
    required this._planChanged,
    required this._motion,
    required this._onLand,
  }) {
    // Builds lockedFocus first, so it hears of the timer before the endings
    // do: a session that ends is unlocked before it is acted on.
    endings = SessionEndings(
      lockedFocus: lockedFocus,
      timer: timer,
      progress: progress,
      autoCycle: autoCycle,
      faces: faces,
      turner: turner,
      clock: _clock,
      checkIn: checkIn,
      tasks: _taskRepository,
    );
  }

  final FacesRepository _facesRepository;
  final Haptics _haptics;
  final Clock _clock;
  final Notifications _notifications;
  final Alerts _alerts;
  final SettingsRepository _settingsRepository;
  final SessionRepository _sessionRepository;
  final FocusLockService _focusLock;
  final PlanRepository? _planRepository;
  final TaskRepository? _taskRepository;
  final Stream<void>? _planChanged;
  final CubeMotion _motion;
  final ValueChanged<FaceSlot> _onLand;

  /// Times the face landed on.
  late final timer = TimerController(
    clock: _clock,
    notifications: _notifications,
    alerts: _alerts,
  );

  /// Today's rounds, goals, current task and its session.
  late final progress = DailyProgress(
    sessionRepository: _sessionRepository,
    settingsRepository: _settingsRepository,
    clock: _clock,
    planRepository: _planRepository,
    planChanged: _planChanged,
  );

  /// Picks the break a finished focus session rolls to.
  late final autoCycle = AutoCycle(
    settingsRepository: _settingsRepository,
    clock: _clock,
  );

  /// What a finished session asks about the current task.
  late final checkIn = CheckInViewModel(clock: _clock);

  /// The faces, and which one's editor is open.
  late final faces = CubeFaces(facesRepository: _facesRepository, timer: timer);

  /// Turns the cube.
  late final turner = CubeTurner(
    haptics: _haptics,
    motion: _motion,
    onLand: _onLand,
    onReturn: timer.restoreArm,
  );

  /// Focus lock at work on the cube.
  late final lockedFocus = LockedFocus(
    settings: _settingsRepository,
    service: _focusLock,
    timer: timer,
    turner: turner,
    faces: faces,
    clock: _clock,
  );

  /// Logs each session that ends, then hops, checks in and rolls.
  late final SessionEndings endings;

  /// What a long-press means.
  late final longPress = CubeLongPress(
    turner: turner,
    faces: faces,
    timer: timer,
  );

  /// The parts whose changes the cube screen shows.
  List<Listenable> get notifying => [
    turner,
    lockedFocus,
    faces,
    timer,
    progress,
    autoCycle,
  ];

  /// Disposes every part.
  void dispose() {
    lockedFocus.dispose();
    endings.dispose();
    turner.dispose();
    faces.dispose();
    timer.dispose();
    progress.dispose();
    autoCycle.dispose();
    checkIn.dispose();
    longPress.dispose();
  }
}
