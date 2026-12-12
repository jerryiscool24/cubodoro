import 'package:flutter/foundation.dart';

/// What a duration face's session is doing, as far as the face shows it.
sealed class FacePhase {
  const new();
}

/// No session is counting down on the face: it is idle or arming.
final class FaceStill extends FacePhase {
  /// The face at rest.
  const new();
}

/// The face's session is counting down, or [paused] partway through.
final class FaceCounting extends FacePhase {
  /// A countdown, [paused] or not, in its [lastMinute] or not.
  const new({this.paused = false, this.lastMinute = false});

  /// Whether the countdown is held: the face's status stays rather than
  /// fading, and its digits are dimmed.
  final bool paused;

  /// Whether the countdown is in its last minute (`AppTheme.lastMinute`).
  final bool lastMinute;

  /// Whether the face is counting down right now: not [paused].
  bool get running => !paused;
}

/// The face's session has just finished: its ring refills as [progress]
/// runs from 0 to 1.
final class FaceFinishing extends FacePhase {
  /// A finish following [progress].
  const new(this.progress);

  /// How far through the finish the face is, 0 to 1.
  final ValueListenable<double> progress;
}
