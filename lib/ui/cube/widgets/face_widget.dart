import 'package:cubodoro/ui/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// One square side of the cube: a static label, turned so it reads upright.
///
/// Real face art (seven-segment digits, the ring) replaces the label in the
/// timer spec.
class FaceWidget extends StatelessWidget {
  /// Creates a face of edge [size] showing [label].
  const new({
    required this.label,
    required this.size,
    this.ringColor,
    this.quarterTurns = 0,
    super.key,
  });

  /// The text on the face.
  final String label;

  /// The cube's edge in logical px; the face's details scale with it.
  final double size;

  /// The duration face's ring colour, or null for the Clock face.
  final Color? ringColor;

  /// Clockwise quarter-turns that make the content read upright.
  final int quarterTurns;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ring = ringColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: AppTheme.faceRadius(size),
        border: ring == null
            ? null
            : Border.all(color: ring, width: size * AppTheme.faceRingFraction),
      ),
      child: RotatedBox(
        quarterTurns: quarterTurns,
        // Inset past the rounded corners and the ring, then shrink a label
        // too long to fit, so it never draws over either.
        child: Padding(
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
        ),
      ),
    );
  }
}
