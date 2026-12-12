import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

const _ink = Color(0xFF1B1B1F);

class _MockCanvas extends Mock implements Canvas {}

void main() {
  setUpAll(() {
    registerFallbackValue(Offset.zero);
    registerFallbackValue(Paint());
  });

  /// The paints of the dots [painter] draws on a [size] canvas, in order.
  List<Paint> dotsPainted(DailyDotsPainter painter, Size size) {
    final canvas = _MockCanvas();
    painter.paint(canvas, size);
    return verify(() => canvas.drawCircle(any(), any(), captureAny())).captured
        .cast<Paint>();
  }

  test('paints one dot per goal slot, filled for each round done and '
      'outlined for the rest', () {
    const painter = DailyDotsPainter(rounds: 3, goal: 8, color: _ink);

    final dots = dotsPainted(painter, const Size(160, 20));

    expect(
      [for (final dot in dots) dot.style],
      [
        ...List.filled(3, PaintingStyle.fill),
        ...List.filled(5, PaintingStyle.stroke),
      ],
    );
    expect(
      dots.map((dot) => dot.color.toARGB32()),
      everyElement(_ink.toARGB32()),
      reason: 'filled and outlined tell rounds apart, not colour',
    );
  });

  test('fills every dot once the goal is reached or passed', () {
    const painter = DailyDotsPainter(rounds: 10, goal: 8, color: _ink);

    final dots = dotsPainted(painter, const Size(160, 20));

    expect(dots, hasLength(8));
    expect(dots.map((dot) => dot.style), everyElement(PaintingStyle.fill));
  });

  test('wraps a goal of more than 8 onto a second row', () {
    expect(DailyDotsPainter.rowsFor(8), 1);
    expect(DailyDotsPainter.rowsFor(9), 2);
    expect(DailyDotsPainter.rowsFor(16), 2);
  });

  group('DailyDotsPainter.shouldRepaint', () {
    const painter = DailyDotsPainter(rounds: 3, goal: 8, color: _ink);

    test('is false for an equal painter', () {
      const same = DailyDotsPainter(rounds: 3, goal: 8, color: _ink);
      expect(same.shouldRepaint(painter), isFalse);
    });

    test('is true when the rounds, goal or colour change', () {
      const rounds = DailyDotsPainter(rounds: 4, goal: 8, color: _ink);
      const goal = DailyDotsPainter(rounds: 3, goal: 10, color: _ink);
      const color = DailyDotsPainter(
        rounds: 3,
        goal: 8,
        color: Color(0xFFFFFFFF),
      );
      expect(rounds.shouldRepaint(painter), isTrue);
      expect(goal.shouldRepaint(painter), isTrue);
      expect(color.shouldRepaint(painter), isTrue);
    });
  });
}
