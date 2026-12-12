import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Today's focus [rounds] against the daily [goal], with the words a screen
/// reader speaks for them.
typedef DailyRounds = ({int rounds, int goal, String semanticsLabel});

/// One square side of the cube, turned so it reads upright.
///
/// The Clock face shows its [label], above today's rounds as dots if given
/// [dailyRounds]. A duration face (one with a
/// [ringColor]) shows [time] as MM:SS in seven-segment digits inside a
/// 24-segment ring of its colour, with its [label] underneath.
///
/// A face being timed passes [ringLit], which lights its ring and repaints
/// only the ring as it changes, and may show a [status] above the digits
/// that fades out as the ring lights. A [paused] face keeps its [status]
/// and dims its digits, so it reads as paused by more than colour.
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
    this.paused = false,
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

  /// Whether the face's session is paused: its [status] stays rather than
  /// fading, and its digits are dimmed.
  final bool paused;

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
            ? _ClockContent(label: label, size: size, dailyRounds: dailyRounds)
            : _DurationContent(face: this, ring: ring, shown: shown),
      ),
    );
  }
}

/// The Clock face's label, with today's rounds as dots below it if given
/// [dailyRounds], inset past the rounded corners and shrunk if too long to
/// fit.
class _ClockContent extends StatelessWidget {
  const new({required this.label, required this.size, this.dailyRounds});

  final String label;
  final double size;
  final DailyRounds? dailyRounds;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: size * AppTheme.faceLabelFraction,
          fontWeight: AppTheme.faceFontWeight,
          color: ink,
        ),
      ),
    );
    final rounds = dailyRounds;
    return Padding(
      padding: EdgeInsets.all(size * AppTheme.faceLabelInsetFraction),
      child: Center(
        child: rounds == null
            ? text
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: text),
                  SizedBox(height: size * AppTheme.faceCaptionGapFraction),
                  _Dots(rounds: rounds, size: size, color: ink),
                ],
              ),
      ),
    );
  }
}

/// Today's [rounds] as a row (or rows) of dots across a face of edge
/// [size], spoken as their semantics label.
class _Dots extends StatelessWidget {
  const new({required this.rounds, required this.size, required this.color});

  final DailyRounds rounds;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final width = size * AppTheme.faceDigitsWidthFraction;
    final cell = width / DailyDotsPainter.dotsPerRow;
    return Semantics(
      label: rounds.semanticsLabel,
      child: SizedBox(
        width: width,
        height: cell * DailyDotsPainter.rowsFor(rounds.goal),
        child: CustomPaint(
          painter: DailyDotsPainter(
            rounds: rounds.rounds,
            goal: rounds.goal,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// A duration [face]'s ring in [ring], with [shown] in digits and the
/// label centred inside it.
class _DurationContent extends StatelessWidget {
  const new({required this.face, required this.ring, required this.shown});

  final FaceWidget face;
  final Color ring;
  final Duration shown;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(face.size * AppTheme.faceRingInsetFraction),
    // The ring repaints every frame while timed: its own layer, with the
    // digits and label in another, keeps that from repainting them.
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _ringPainter(),
        child: RepaintBoundary(
          child: Center(
            child: _Readout(face: face, shown: shown),
          ),
        ),
      ),
    ),
  );

  /// The ring: following the face's ring light if given, otherwise unlit.
  SegmentRingPainter _ringPainter() {
    final lit = face.ringLit;
    final track = AppTheme.ringTrackColor(ring);
    return lit == null
        ? SegmentRingPainter(lit: 0, color: ring, trackColor: track)
        : SegmentRingPainter.live(lit: lit, color: ring, trackColor: track);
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

/// [shown] in seven-segment digits, dimmed if [face] is paused.
class _Digits extends StatelessWidget {
  const new({required this.face, required this.shown});

  final FaceWidget face;
  final Duration shown;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: face.size * AppTheme.faceDigitsWidthFraction,
      height: face.size * AppTheme.faceDigitsHeightFraction,
      child: CustomPaint(
        painter: SevenSegmentPainter(
          text: _mmss(shown),
          color: face.paused
              ? AppTheme.pausedDigitColor(colors)
              : AppTheme.digitColor(colors),
          offColor: AppTheme.digitOffColor(colors),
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
