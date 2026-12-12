import 'dart:math' as math;

import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/clock_face_content.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One square side of the cube, turned so it reads upright.
///
/// The Clock face shows its [label], above today's rounds as dots if given
/// [dailyRounds]. A duration face (one with a
/// [ringColor]) shows [time] as MM:SS in seven-segment digits inside a
/// 24-segment ring of its colour, with its [label] underneath.
///
/// A face being timed passes [ringLit], which lights its ring and repaints
/// only the ring as it changes, and may show a [status] above the digits
/// that fades out as the ring lights. Its [phase] says what its session is
/// doing:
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
/// pulses: no glow and no digit pulse.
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
    this.ringLit,
    this.status,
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

  /// How much of a duration face's ring is lit, 0 to 1; unlit when null.
  final ValueListenable<double>? ringLit;

  /// A word shown above a duration face's digits, such as "starting",
  /// fading out as [ringLit] rises; nothing when null.
  final String? status;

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
            : _DurationContent(face: this, ring: ring, shown: shown),
      ),
    );
  }
}

/// A duration [face]'s ring in [ring], with [shown] in digits and the
/// label centred inside it.
class _DurationContent extends StatefulWidget {
  const new({required this.face, required this.ring, required this.shown});

  final FaceWidget face;
  final Color ring;
  final Duration shown;

  @override
  State<_DurationContent> createState() => _DurationContentState();
}

class _DurationContentState extends State<_DurationContent>
    with SingleTickerProviderStateMixin {
  /// The leading segment's glow pulse, repeating while counting down.
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: AppTheme.countdownPulse,
  );

  /// Whether the leading segment glows: while counting down, unless the
  /// device asks for reduced motion.
  bool _glows = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateGlow();
  }

  @override
  void didUpdateWidget(_DurationContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateGlow();
  }

  void _updateGlow() {
    _glows = widget.face.running && !MediaQuery.disableAnimationsOf(context);
    if (_glows) {
      if (!_glow.isAnimating) _glow.repeat();
    } else {
      _glow
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final face = widget.face;
    return Padding(
      padding: EdgeInsets.all(face.size * AppTheme.faceRingInsetFraction),
      // The ring repaints every frame while timed: its own layer, with the
      // digits and label in another, keeps that from repainting them.
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ringPainter(),
          child: RepaintBoundary(
            child: Center(
              child: _Readout(face: face, shown: widget.shown),
            ),
          ),
        ),
      ),
    );
  }

  /// The ring: bursting and refilling as a finish runs, otherwise following
  /// the face's ring light if given, glowing while counting down; unlit
  /// with neither. Warm in the last minute.
  SegmentRingPainter _ringPainter() {
    final face = widget.face;
    final ring = face.lastMinute ? AppTheme.lastMinuteRingColor : widget.ring;
    final track = AppTheme.ringTrackColor(ring);
    if (face.phase case FaceFinishing(progress: final finish)) {
      return SegmentRingPainter.live(
        lit: finish,
        burst: finish,
        color: ring,
        trackColor: track,
      );
    }
    final lit = face.ringLit;
    if (lit == null) {
      return SegmentRingPainter(lit: 0, color: ring, trackColor: track);
    }
    return SegmentRingPainter.live(
      lit: lit,
      color: ring,
      trackColor: track,
      glow: _glows ? _glow : null,
      glowColor: face.lastMinute ? AppTheme.lastMinuteGlowColor : null,
    );
  }
}

/// A duration [face]'s status, digits showing [shown] and label, stacked.
class _Readout extends StatelessWidget {
  const new({required this.face, required this.shown});

  final FaceWidget face;
  final Duration shown;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final size = face.size;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            _Digits(face: face, shown: shown),
            if (face.status case final status?)
              // Above the digits without moving them, so they stay put
              // when the status goes.
              Positioned(
                left: 0,
                right: 0,
                bottom:
                    size *
                    (AppTheme.faceDigitsHeightFraction +
                        AppTheme.faceCaptionGapFraction),
                child: _Status(face: face, status: status),
              ),
          ],
        ),
        SizedBox(height: size * AppTheme.faceCaptionGapFraction),
        SizedBox(
          width: size * AppTheme.faceDigitsWidthFraction,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              face.label,
              maxLines: 1,
              style: AppTheme.faceCaptionStyle(colors, size),
            ),
          ),
        ),
      ],
    );
  }
}

/// [shown] in seven-segment digits, dimmed if [face] is paused. In the last
/// minute of a countdown they pulse, growing and settling back over
/// [AppTheme.lastMinutePulse], each time [shown] changes.
class _Digits extends StatefulWidget {
  const new({required this.face, required this.shown});

  final FaceWidget face;
  final Duration shown;

  @override
  State<_Digits> createState() => _DigitsState();
}

class _DigitsState extends State<_Digits> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppTheme.lastMinutePulse,
  );

  bool get _pulses =>
      widget.face.running &&
      widget.face.lastMinute &&
      !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pulses) {
      if (!_pulse.isAnimating) _pulse.forward(from: 0);
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didUpdateWidget(_Digits oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_pulses) {
      _pulse.value = 0;
    } else if (widget.shown != oldWidget.shown || !oldWidget.face.lastMinute) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final face = widget.face;
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: face.size * AppTheme.faceDigitsWidthFraction,
      height: face.size * AppTheme.faceDigitsHeightFraction,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => Transform.scale(
          scale:
              1 +
              AppTheme.lastMinuteDigitPulse * math.sin(_pulse.value * math.pi),
          child: child,
        ),
        // Its own layer, so the pulse scales the digits without repainting
        // them.
        child: RepaintBoundary(
          child: CustomPaint(
            painter: SevenSegmentPainter(
              text: _mmss(widget.shown),
              color: face.paused
                  ? AppTheme.pausedDigitColor(colors)
                  : AppTheme.digitColor(colors),
              offColor: AppTheme.digitOffColor(colors),
            ),
          ),
        ),
      ),
    );
  }

  /// [time] as minutes and seconds, each at least two digits: `05:00`,
  /// `120:00`.
  static String _mmss(Duration time) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(time.inMinutes)}:'
        '${twoDigits(time.inSeconds.remainder(60))}';
  }
}

/// [status] in caption type above a duration [face]'s digits, fading out
/// as its ring lights unless it is paused.
class _Status extends StatelessWidget {
  const new({required this.face, required this.status});

  final FaceWidget face;
  final String status;

  @override
  Widget build(BuildContext context) {
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        status,
        maxLines: 1,
        style: AppTheme.faceCaptionStyle(
          Theme.of(context).colorScheme,
          face.size,
        ),
      ),
    );
    final lit = face.ringLit;
    if (lit == null || face.paused) return text;
    return ValueListenableBuilder<double>(
      valueListenable: lit,
      builder: (context, value, child) =>
          Opacity(opacity: (1 - value).clamp(0.0, 1.0), child: child),
      child: text,
    );
  }
}
