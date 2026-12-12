import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Today's focus rounds against the daily goal, with the words a screen
/// reader speaks for them.
typedef DailyRounds = ({int rounds, int goal, String semanticsLabel});

/// The Clock face's label, with today's rounds as dots below it if given
/// [dailyRounds], inset past the rounded corners and shrunk if too long to
/// fit.
class ClockFaceContent extends StatelessWidget {
  /// Creates the content of a Clock face of edge [size].
  const new({
    required this.label,
    required this.size,
    this.dailyRounds,
    super.key,
  });

  /// The text on the face.
  final String label;

  /// The cube's edge in logical px; the content scales with it.
  final double size;

  /// Today's focus rounds, shown as dots; none when null.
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
          fontFamily: AppTheme.headingFont,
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
            doneColor: AppTheme.completedRoundColor,
          ),
        ),
      ),
    );
  }
}
