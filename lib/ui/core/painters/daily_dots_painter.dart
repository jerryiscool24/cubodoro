import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Paints today's focus rounds against the daily goal: one dot per goal
/// slot, [dotsPerRow] to a row, centred on the canvas.
///
/// A dot is filled in [doneColor] for each round done and outlined in
/// [color] for the rest, so the count reads by shape as well as by colour.
class DailyDotsPainter extends CustomPainter {
  /// Creates dots for [rounds] done out of [goal].
  const new({
    required this.rounds,
    required this.goal,
    required this.color,
    required this.doneColor,
  }) : assert(rounds >= 0, 'rounds cannot be negative'),
       assert(goal > 0, 'the goal must be at least one round');

  /// The most dots in one row; a larger goal wraps onto more rows.
  static const int dotsPerRow = 8;

  /// A dot's diameter as a fraction of the cell it sits in.
  static const double dotFraction = 0.6;

  /// An outlined dot's stroke as a fraction of its diameter.
  static const double strokeFraction = 0.15;

  /// Focus rounds completed today.
  final int rounds;

  /// The daily goal: how many dots to draw.
  final int goal;

  /// The colour of the outlined dots: the rounds still to do.
  final Color color;

  /// The colour of the filled dots: the rounds done.
  final Color doneColor;

  /// The rows of dots a [goal] takes.
  static int rowsFor(int goal) => (goal / dotsPerRow).ceil();

  @override
  void paint(Canvas canvas, Size size) {
    final rows = rowsFor(goal);
    final columns = math.min(goal, dotsPerRow);
    final cell = math.min(size.width / dotsPerRow, size.height / rows);
    final diameter = cell * dotFraction;
    final stroke = diameter * strokeFraction;
    final top = (size.height - rows * cell) / 2;
    for (var i = 0; i < goal; i++) {
      final row = i ~/ dotsPerRow;
      final inRow = row == rows - 1 ? goal - row * dotsPerRow : columns;
      final left = (size.width - inRow * cell) / 2;
      final center = Offset(
        left + (i % dotsPerRow + 0.5) * cell,
        top + (row + 0.5) * cell,
      );
      final done = i < rounds;
      final paint = Paint()
        ..color = done ? doneColor : color
        ..style = done ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = stroke;
      // An outline is centred on its path: inset it to match a filled dot.
      final radius = done ? diameter / 2 : (diameter - stroke) / 2;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(DailyDotsPainter oldDelegate) =>
      oldDelegate.rounds != rounds ||
      oldDelegate.goal != goal ||
      oldDelegate.color != color ||
      oldDelegate.doneColor != doneColor;
}
