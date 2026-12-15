import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:meta/meta.dart';

/// Everything around Focus lock that `LockRules` decides from, at one
/// moment. Read it afresh for each question; it is never kept.
@immutable
final class LockScene {
  /// Creates the scene.
  const new({
    required this.timer,
    required this.front,
    required this.isOn,
    required this.inBackground,
    required this.pinsApp,
    required this.isLockPending,
    required this.isLockOverdue,
  });

  /// Where the timer is.
  final TimerState timer;

  /// The face in front, or null for the Clock face.
  final Face? front;

  /// Whether Focus lock is on.
  final bool isOn;

  /// Whether the app is not in front.
  final bool inBackground;

  /// Whether the platform locks by pinning the app, which only works with
  /// the app in front.
  final bool pinsApp;

  /// Whether the last lock asked for still waits for its answer.
  final bool isLockPending;

  /// Whether it has waited for too long.
  final bool isLockOverdue;
}
