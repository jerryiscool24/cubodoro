import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Paints a ring of [segmentCount] arcs filling the canvas, lit clockwise
/// from 12 o'clock for the [lit] fraction of the way round.
///
/// A segment on the boundary is lit only in part, so the ring can fill and
/// drain smoothly rather than a segment at a time. A ring made with
/// [SegmentRingPainter.live] follows a listenable and repaints itself as it
/// changes, without its widget rebuilding.
class SegmentRingPainter extends CustomPainter {
  /// Creates a ring lit for [lit] (0 to 1) of the way round in [color],
  /// with the rest in [trackColor].
  const new({
    required double lit,
    required this.color,
    required this.trackColor,
  }) : assert(lit >= 0 && lit <= 1, 'lit must be between 0 and 1'),
       _fixedLit = lit,
       _liveLit = null;

  /// Creates a ring lit for as much of the way round as [lit] holds (0 to
  /// 1), repainting whenever [lit] changes.
  new live({
    required ValueListenable<double> lit,
    required this.color,
    required this.trackColor,
  }) : _fixedLit = 0,
       _liveLit = lit,
       super(repaint: lit);

  /// How many segments make up the ring.
  static const int segmentCount = 24;

  /// The ring's thickness as a fraction of the canvas's shorter side.
  static const double thicknessFraction = 0.06;

  /// The gap between two segments, in radians.
  static const double _gap = math.pi / 72;

  /// The lit fraction of the ring, 0 (unlit) to 1 (fully lit).
  double get lit => _liveLit?.value.clamp(0.0, 1.0) ?? _fixedLit;

  final double _fixedLit;
  final ValueListenable<double>? _liveLit;

  /// Colour of the lit part of the ring.
  final Color color;

  /// Colour of the unlit part of the ring.
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final thickness = size.shortestSide * thicknessFraction;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - thickness) / 2,
    );
    Paint stroke(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness;
    final track = stroke(trackColor);
    final on = stroke(color);

    const step = 2 * math.pi / segmentCount;
    const sweep = step - _gap;
    final litSegments = lit * segmentCount;
    for (var i = 0; i < segmentCount; i++) {
      // Start at 12 o'clock, half a gap in, and go clockwise.
      final start = -math.pi / 2 + i * step + _gap / 2;
      final litPart = (litSegments - i).clamp(0.0, 1.0);
      if (litPart < 1) canvas.drawArc(rect, start, sweep, false, track);
      if (litPart > 0) {
        canvas.drawArc(rect, start, sweep * litPart, false, on);
      }
    }
  }

  @override
  bool shouldRepaint(SegmentRingPainter oldDelegate) =>
      _liveLit != oldDelegate._liveLit ||
      lit != oldDelegate.lit ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor;
}
