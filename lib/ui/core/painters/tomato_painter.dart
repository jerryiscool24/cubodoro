import 'package:material_ui/material_ui.dart';

/// Paints one tomato: a round fruit with a small stalk, filled in [color]
/// when [filled], outlined in it otherwise, so an estimate reads by shape
/// as well as by colour.
class TomatoPainter extends CustomPainter {
  /// Creates a tomato, [filled] or outlined, in [color].
  const new({required this.filled, required this.color});

  /// The fruit's diameter as a fraction of the canvas's shorter side.
  static const double fruitFraction = 0.6;

  /// An outlined fruit's stroke as a fraction of its diameter.
  static const double strokeFraction = 0.12;

  /// How far the fruit sits below the canvas's centre, as a fraction of
  /// its diameter, so fruit and stalk together are centred.
  static const double dropFraction = 0.08;

  /// The stalk's height, and half the width of its leaf, as a fraction of
  /// the fruit's radius.
  static const double stalkFraction = 0.35;

  /// How far below the top of the fruit the leaf sits, as a fraction of
  /// its radius.
  static const double leafDropFraction = 0.05;

  /// Whether the fruit is filled: a Pomodoro counted in the estimate.
  final bool filled;

  /// The colour of the fruit and its stalk.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = size.shortestSide * fruitFraction;
    final stroke = diameter * strokeFraction;
    final centre = size.center(Offset(0, diameter * dropFraction));
    final radius = diameter / 2;
    final fruit = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(centre, filled ? radius : radius - stroke / 2, fruit);
    final top = centre.dy - radius;
    final stalkLength = radius * stalkFraction;
    final leafY = top + radius * leafDropFraction;
    final stalk = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas
      ..drawLine(
        Offset(centre.dx, top),
        Offset(centre.dx, top - stalkLength),
        stalk,
      )
      ..drawLine(
        Offset(centre.dx - stalkLength, leafY),
        Offset(centre.dx + stalkLength, leafY),
        stalk,
      );
  }

  @override
  bool shouldRepaint(TomatoPainter oldDelegate) =>
      oldDelegate.filled != filled || oldDelegate.color != color;
}
