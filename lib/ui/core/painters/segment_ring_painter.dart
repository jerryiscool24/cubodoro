import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Paints a ring of [segmentCount] arcs filling the canvas, lit clockwise
/// from 12 o'clock for the [lit] fraction of the way round.
///
/// Its segments are [weight] times their usual thickness. A segment on
/// the boundary is lit only in part, so the ring can fill and
/// drain smoothly rather than a segment at a time. A ring made with
/// [SegmentRingPainter.live] follows a listenable and repaints itself as it
/// changes, without its widget rebuilding. It may also follow a [glow]
/// pulse, which haloes the leading lit segment in [glowColor], and a
/// [burst], which sends a fading ring out from it.
class SegmentRingPainter extends CustomPainter {
  /// Creates a ring lit for [lit] (0 to 1) of the way round in [color],
  /// with the rest in [trackColor].
  const new({
    required double lit,
    required this.color,
    required this.trackColor,
    this.weight = 1,
  }) : assert(lit >= 0 && lit <= 1, 'lit must be between 0 and 1'),
       _fixedLit = lit,
       _liveLit = null,
       _glow = null,
       _burst = null,
       glowColor = null;

  /// Creates a ring lit for as much of the way round as [lit] holds (0 to
  /// 1), repainting whenever [lit] changes.
  ///
  /// Given a [glow] pulse (0 to 1, repeating) the leading lit segment glows
  /// in [glowColor] (or [color]), brightest mid-pulse. Given a [burst] (0
  /// to 1) a ring bursts outward from this one and fades as it rises; it
  /// is gone at 1.
  new live({
    required ValueListenable<double> lit,
    required this.color,
    required this.trackColor,
    ValueListenable<double>? glow,
    this.glowColor,
    ValueListenable<double>? burst,
    this.weight = 1,
  }) : _fixedLit = 0,
       _liveLit = lit,
       _glow = glow,
       _burst = burst,
       super(repaint: Listenable.merge([lit, glow, burst]));

  /// How many segments make up the ring.
  static const int segmentCount = 24;

  /// The ring's thickness as a fraction of the canvas's shorter side.
  static const double thicknessFraction = 0.06;

  /// The gap between two segments, in radians.
  static const double _gap = math.pi / 72;

  /// How wide the leading segment's glow is, in ring thicknesses.
  static const double _glowWidth = 2.2;

  /// How soft the leading segment's glow is: its blur, in ring thicknesses.
  static const double _glowBlur = 0.6;

  /// The glow's opacity at the quietest and brightest points of a pulse.
  static const double _glowMinOpacity = 0.25;

  /// See [_glowMinOpacity].
  static const double _glowMaxOpacity = 0.7;

  /// How far a burst spreads out past the ring at its end, in ring
  /// thicknesses.
  static const double _burstSpread = 3;

  /// The lit fraction of the ring, 0 (unlit) to 1 (fully lit).
  double get lit => _liveLit?.value.clamp(0.0, 1.0) ?? _fixedLit;

  /// How far through its pulse the leading segment's glow is, 0 to 1, or
  /// null when the ring does not glow.
  double? get glow => _glow?.value;

  /// How far the burst has spread, 0 to 1: 1 when there is none.
  double get burst => _burst?.value.clamp(0.0, 1.0) ?? 1;

  final double _fixedLit;
  final ValueListenable<double>? _liveLit;
  final ValueListenable<double>? _glow;
  final ValueListenable<double>? _burst;

  /// Colour of the lit part of the ring.
  final Color color;

  /// Colour of the unlit part of the ring.
  final Color trackColor;

  /// Colour of the leading segment's glow; [color] when null.
  final Color? glowColor;

  /// How many times its usual thickness ([thicknessFraction]) the ring is
  /// drawn. It thickens inward, keeping its outer edge.
  final double weight;

  @override
  void paint(Canvas canvas, Size size) {
    final thickness = size.shortestSide * thicknessFraction * weight;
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
    _paintBurst(canvas, rect, thickness);
    if (glow case final pulse? when litSegments > 0) {
      // The leading segment: the last one lit, even if only in part.
      final i = litSegments.ceil() - 1;
      final litPart = (litSegments - i).clamp(0.0, 1.0);
      final brightness = (1 - math.cos(2 * math.pi * pulse)) / 2;
      final opacity =
          _glowMinOpacity + (_glowMaxOpacity - _glowMinOpacity) * brightness;
      canvas.drawArc(
        rect,
        -math.pi / 2 + i * step + _gap / 2,
        sweep * litPart,
        false,
        stroke((glowColor ?? color).withValues(alpha: opacity))
          ..strokeWidth = thickness * _glowWidth
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            thickness * _glowBlur,
          ),
      );
    }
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

  /// A ring in [color] spreading out from [rect] and fading as [burst]
  /// rises; nothing once it reaches 1.
  void _paintBurst(Canvas canvas, Rect rect, double thickness) {
    final spread = burst;
    if (spread >= 1) return;
    canvas.drawCircle(
      rect.center,
      rect.width / 2 + thickness * _burstSpread * spread,
      Paint()
        ..color = color.withValues(alpha: color.a * (1 - spread))
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness * (1 - spread),
    );
  }

  @override
  bool shouldRepaint(SegmentRingPainter oldDelegate) =>
      _liveLit != oldDelegate._liveLit ||
      _glow != oldDelegate._glow ||
      _burst != oldDelegate._burst ||
      lit != oldDelegate.lit ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor ||
      glowColor != oldDelegate.glowColor ||
      weight != oldDelegate.weight;
}
