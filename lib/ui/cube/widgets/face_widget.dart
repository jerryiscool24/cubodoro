import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/clock_face_content.dart';
import 'package:cubodoro/ui/cube/widgets/duration_face_content.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One square side of the cube, turned so it reads upright.
///
/// The Clock face shows its [label], above today's rounds as dots if given
/// [dailyRounds]. A duration face (one with a
/// [ringColor]) shows [time] as MM:SS in seven-segment digits inside a
/// 24-segment ring of its colour, with its [label] underneath and its
/// [kind] under that, so focus and break faces differ by more than colour.
/// A focus face running with a plan shows the current [task] between the
/// digits and the label.
///
/// A face being timed passes [ringLit], which lights its ring and repaints
/// only the ring as it changes, and may show a [status] above the digits.
/// While arming the status fades out as the ring lights; while counting
/// down it stays. Its [phase] says what its session is doing:
///
/// - [FaceCounting]: the ring's leading segment glows, pulsing every
///   [AppTheme.countdownPulse]. In the last minute the ring turns warm red
///   and orange, and the digits pulse each time they change. A paused face
///   keeps its [status] and dims its digits, and neither glows nor pulses,
///   so it reads as paused by more than colour.
/// - [FaceFinishing]: the ring bursts and refills as the finish runs from
///   0 to 1, following the finish rather than [ringLit].
///
/// With Reduce Motion on ([MediaQuery.disableAnimationsOf]) nothing
/// pulses or spreads: no glow, no digit pulse, and a finish refills the
/// ring without a burst.
class FaceWidget extends StatelessWidget {
  /// Creates a face of edge [size] showing [label].
  ///
  /// Give both [ringColor] and [time] for a duration face, or neither for
  /// the Clock face.
  const new({
    required this.label,
    required this.size,
    this.ringColor,
    this.time,
    this.kind,
    this.ringLit,
    this.status,
    this.task,
    this.phase = const FaceStill(),
    this.quarterTurns = 0,
    this.dailyRounds,
    super.key,
  }) : assert(
         (ringColor == null) == (time == null),
         'a duration face needs both ringColor and time',
       );

  /// The text on the face.
  final String label;

  /// The cube's edge in logical px; the face's details scale with it.
  final double size;

  /// The duration face's ring colour, or null for the Clock face.
  final Color? ringColor;

  /// The time a duration face shows, or null for the Clock face.
  final Duration? time;

  /// A word for what a duration face times, such as "focus", shown under
  /// its [label]; nothing when null.
  final String? kind;

  /// How much of a duration face's ring is lit, 0 to 1; unlit when null.
  final ValueListenable<double>? ringLit;

  /// A word shown above a duration face's digits, such as "starting",
  /// fading out as [ringLit] rises; nothing when null.
  final String? status;

  /// The task shown under a duration face's digits, as it reads (see
  /// `TaskLine`); nothing when null.
  final String? task;

  /// What the face's session is doing: still, counting down or finishing.
  final FacePhase phase;

  /// Whether the face is counting down right now, not paused.
  bool get running => switch (phase) {
    FaceCounting(:final running) => running,
    _ => false,
  };

  /// Whether the face's session is paused.
  bool get paused => switch (phase) {
    FaceCounting(:final paused) => paused,
    _ => false,
  };

  /// Whether the face's countdown is in its last minute: the ring is warm.
  bool get lastMinute => switch (phase) {
    FaceCounting(:final lastMinute) => lastMinute,
    _ => false,
  };

  /// Clockwise quarter-turns that make the content read upright.
  final int quarterTurns;

  /// Today's focus rounds, shown as dots on the Clock face; none when null.
  final DailyRounds? dailyRounds;

  @override
  Widget build(BuildContext context) {
    final ring = ringColor;
    final shown = time;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppTheme.faceRadius(size),
      ),
      child: RotatedBox(
        quarterTurns: quarterTurns,
        child: ring == null || shown == null
            ? ClockFaceContent(
                label: label,
                size: size,
                dailyRounds: dailyRounds,
              )
            : DurationFaceContent(face: this, ring: ring, shown: shown),
      ),
    );
  }
}
