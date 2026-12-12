import 'package:material_ui/material_ui.dart';

/// One bar of a seven-segment digit, named the standard way: [a] top, then
/// clockwise [b] to [f], and [g] the middle bar.
enum Segment {
  /// Top bar.
  a,

  /// Upper-right bar.
  b,

  /// Lower-right bar.
  c,

  /// Bottom bar.
  d,

  /// Lower-left bar.
  e,

  /// Upper-left bar.
  f,

  /// Middle bar.
  g;

  /// The segments lit to show [digit], a single character `0` to `9`, in
  /// [Segment] order.
  ///
  /// Throws an [ArgumentError] for anything else.
  static List<Segment> litFor(String digit) {
    final lit = _table[digit];
    if (lit == null) {
      throw ArgumentError.value(digit, 'digit', 'must be one of 0 to 9');
    }
    return [
      for (final segment in values)
        if (lit.contains(segment.name)) segment,
    ];
  }

  static const Map<String, String> _table = {
    '0': 'abcdef',
    '1': 'bc',
    '2': 'abdeg',
    '3': 'abcdg',
    '4': 'bcfg',
    '5': 'acdfg',
    '6': 'acdefg',
    '7': 'abc',
    '8': 'abcdefg',
    '9': 'abcdfg',
  };
}

/// Paints [text], digits and colons such as `25:00`, as seven-segment
/// digits, scaled to fit and centred in the canvas.
///
/// Drawn from paths, not a font, so it stays sharp at any size.
class SevenSegmentPainter extends CustomPainter {
  /// Creates a painter for [text] with lit segments in [color] and unlit
  /// ones in [offColor].
  const new({required this.text, required this.color, required this.offColor});

  /// The digits and colons to show.
  final String text;

  /// Colour of lit segments and colons.
  final Color color;

  /// Colour of unlit segments, the faint "8" behind every digit.
  final Color offColor;

  /// A digit cell's width as a fraction of its height.
  static const double _digitAspect = 0.56;

  /// A segment's thickness as a fraction of the digit's width.
  static const double _thickness = 0.2;

  /// The gap between two cells as a fraction of the digit's width.
  static const double _spacing = 0.22;

  /// A colon cell's width as a fraction of the digit's width.
  static const double _colonWidth = 0.3;

  /// The gap where two segments meet, as a fraction of their thickness.
  static const double _joint = 0.18;

  /// How far down the cell the colon's dots sit, as fractions of the
  /// digit's height: level with the middle of each half of a digit.
  static const List<double> _colonDots = [0.3, 0.7];

  @override
  void paint(Canvas canvas, Size size) {
    if (text.isEmpty) return;

    // Lay the cells out in units of one digit's width, then scale to fit.
    final widths = [
      for (final char in text.split(''))
        if (char == ':') _colonWidth else 1.0,
    ];
    final totalWidth =
        widths.fold<double>(0, (sum, w) => sum + w) +
        _spacing * (widths.length - 1);
    const totalHeight = 1 / _digitAspect;
    final unit = (size.width / totalWidth).clamp(0, size.height / totalHeight);
    final digitWidth = unit.toDouble();
    final digitHeight = digitWidth * totalHeight;

    final lit = Paint()..color = color;
    final off = Paint()..color = offColor;
    var x = (size.width - totalWidth * digitWidth) / 2;
    final top = (size.height - digitHeight) / 2;

    final chars = text.split('');
    for (var i = 0; i < chars.length; i++) {
      final origin = Offset(x, top);
      if (chars[i] == ':') {
        _paintColon(canvas, origin, digitWidth, digitHeight, lit);
      } else {
        final on = Segment.litFor(chars[i]);
        for (final segment in Segment.values) {
          canvas.drawPath(
            _segmentPath(segment, origin, digitWidth, digitHeight),
            on.contains(segment) ? lit : off,
          );
        }
      }
      x += (widths[i] + _spacing) * digitWidth;
    }
  }

  void _paintColon(
    Canvas canvas,
    Offset origin,
    double digitWidth,
    double digitHeight,
    Paint paint,
  ) {
    final dot = digitWidth * _thickness;
    final cx = origin.dx + digitWidth * _colonWidth / 2;
    for (final fraction in _colonDots) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx, origin.dy + digitHeight * fraction),
          width: dot,
          height: dot,
        ),
        paint,
      );
    }
  }

  /// The hexagonal bar of [segment] in a digit cell at [origin].
  static Path _segmentPath(Segment segment, Offset origin, double w, double h) {
    final t = w * _thickness;
    final half = t / 2;
    final gap = t * _joint;
    final left = half;
    final right = w - half;
    final top = half;
    final middle = h / 2;
    final bottom = h - half;

    final (start, end) = switch (segment) {
      Segment.a => (Offset(left, top), Offset(right, top)),
      Segment.b => (Offset(right, top), Offset(right, middle)),
      Segment.c => (Offset(right, middle), Offset(right, bottom)),
      Segment.d => (Offset(left, bottom), Offset(right, bottom)),
      Segment.e => (Offset(left, middle), Offset(left, bottom)),
      Segment.f => (Offset(left, top), Offset(left, middle)),
      Segment.g => (Offset(left, middle), Offset(right, middle)),
    };

    final horizontal = start.dy == end.dy;
    // Unit vectors along the bar and across it.
    final along = horizontal ? const Offset(1, 0) : const Offset(0, 1);
    final across = horizontal ? const Offset(0, 1) : const Offset(1, 0);
    final a = origin + start + along * gap;
    final b = origin + end - along * gap;

    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(
        (a + along * half - across * half).dx,
        (a + along * half - across * half).dy,
      )
      ..lineTo(
        (b - along * half - across * half).dx,
        (b - along * half - across * half).dy,
      )
      ..lineTo(b.dx, b.dy)
      ..lineTo(
        (b - along * half + across * half).dx,
        (b - along * half + across * half).dy,
      )
      ..lineTo(
        (a + along * half + across * half).dx,
        (a + along * half + across * half).dy,
      )
      ..close();
  }

  @override
  bool shouldRepaint(SevenSegmentPainter oldDelegate) =>
      text != oldDelegate.text ||
      color != oldDelegate.color ||
      offColor != oldDelegate.offColor;
}
