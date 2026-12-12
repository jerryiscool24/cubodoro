import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One square side of the cube, turned so it reads upright.
///
/// The Clock face shows its [label]. A duration face (one with a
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ring = ringColor;
    final shown = time;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: AppTheme.faceRadius(size),
      ),
      child: RotatedBox(
        quarterTurns: quarterTurns,
        child: ring == null || shown == null
            ? _clockContent(colors)
            : _durationContent(colors, ring, shown),
      ),
    );
  }

  /// The label alone, inset past the rounded corners and shrunk if too long
  /// to fit.
  Widget _clockContent(ColorScheme colors) => Padding(
    padding: EdgeInsets.all(size * AppTheme.faceLabelInsetFraction),
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: size * AppTheme.faceLabelFraction,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
      ),
    ),
  );

  /// The ring, with the digits and the label centred inside it.
  Widget _durationContent(ColorScheme colors, Color ring, Duration shown) =>
      Padding(
        padding: EdgeInsets.all(size * AppTheme.faceRingInsetFraction),
        // The ring repaints every frame while timed: its own layer, with
        // the digits and label in another, keeps that from repainting them.
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _ringPainter(ring),
            child: RepaintBoundary(
              child: Center(child: _readout(colors, shown)),
            ),
          ),
        ),
      );

  /// The status, digits and label, stacked.
  Widget _readout(ColorScheme colors, Duration shown) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: size * AppTheme.faceDigitsWidthFraction,
            height: size * AppTheme.faceDigitsHeightFraction,
            child: CustomPaint(
              painter: SevenSegmentPainter(
                text: _mmss(shown),
                color: paused
                    ? AppTheme.pausedDigitColor(colors)
                    : AppTheme.digitColor(colors),
                offColor: AppTheme.digitOffColor(colors),
              ),
            ),
          ),
          if (status case final status?)
            // Above the digits without moving them, so they stay
            // put when the status goes.
            Positioned(
              left: 0,
              right: 0,
              bottom:
                  size *
                  (AppTheme.faceDigitsHeightFraction +
                      AppTheme.faceCaptionGapFraction),
              child: _status(colors, status),
            ),
        ],
      ),
      SizedBox(height: size * AppTheme.faceCaptionGapFraction),
      SizedBox(
        width: size * AppTheme.faceDigitsWidthFraction,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: size * AppTheme.faceCaptionFraction,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    ],
  );

  /// The ring: following [ringLit] if given, otherwise unlit.
  SegmentRingPainter _ringPainter(Color ring) {
    final lit = ringLit;
    final track = AppTheme.ringTrackColor(ring);
    return lit == null
        ? SegmentRingPainter(lit: 0, color: ring, trackColor: track)
        : SegmentRingPainter.live(lit: lit, color: ring, trackColor: track);
  }

  /// [status] in caption type, fading out as [ringLit] rises unless
  /// [paused].
  Widget _status(ColorScheme colors, String status) {
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        status,
        maxLines: 1,
        style: TextStyle(
          fontSize: size * AppTheme.faceCaptionFraction,
          fontWeight: FontWeight.w600,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
    final lit = ringLit;
    if (lit == null || paused) return text;
    return ValueListenableBuilder<double>(
      valueListenable: lit,
      builder: (context, value, child) =>
          Opacity(opacity: (1 - value).clamp(0.0, 1.0), child: child),
      child: text,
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
