import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// One square side of the cube, turned so it reads upright.
///
/// The Clock face shows its [label]. A duration face (one with a
/// [ringColor]) shows [time] as MM:SS in seven-segment digits inside a
/// 24-segment ring of its colour, with its [label] underneath.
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
        child: CustomPaint(
          painter: SegmentRingPainter(
            lit: 0,
            color: ring,
            trackColor: AppTheme.ringTrackColor(ring),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: size * AppTheme.faceDigitsWidthFraction,
                  height: size * AppTheme.faceDigitsHeightFraction,
                  child: CustomPaint(
                    painter: SevenSegmentPainter(
                      text: _mmss(shown),
                      color: AppTheme.digitColor(colors),
                      offColor: AppTheme.digitOffColor(colors),
                    ),
                  ),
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
            ),
          ),
        ),
      );

  /// [time] as minutes and seconds, each at least two digits: `05:00`,
  /// `120:00`.
  static String _mmss(Duration time) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(time.inMinutes)}:'
        '${twoDigits(time.inSeconds.remainder(60))}';
  }
}
