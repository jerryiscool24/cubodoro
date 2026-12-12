import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _red = Color(0xFFEF5350);
const _faintRed = Color(0x4DEF5350);

void main() {
  test('the ring has 24 segments', () {
    expect(SegmentRingPainter.segmentCount, 24);
  });

  group('SegmentRingPainter.shouldRepaint', () {
    const painter = SegmentRingPainter(
      lit: 0.5,
      color: _red,
      trackColor: _faintRed,
    );

    test('is false for an equal painter', () {
      const same = SegmentRingPainter(
        lit: 0.5,
        color: _red,
        trackColor: _faintRed,
      );
      expect(same.shouldRepaint(painter), isFalse);
    });

    test('is true when the lit fraction changes', () {
      const next = SegmentRingPainter(
        lit: 0.49,
        color: _red,
        trackColor: _faintRed,
      );
      expect(next.shouldRepaint(painter), isTrue);
    });

    test('is true when either colour changes', () {
      const lit = SegmentRingPainter(
        lit: 0.5,
        color: Color(0xFF42A5F5),
        trackColor: _faintRed,
      );
      const track = SegmentRingPainter(
        lit: 0.5,
        color: _red,
        trackColor: Color(0x4D42A5F5),
      );
      expect(lit.shouldRepaint(painter), isTrue);
      expect(track.shouldRepaint(painter), isTrue);
    });
  });

  group('SegmentRingPainter weight', () {
    // On a 100 px canvas a ring is 6 px thick (6%).
    const size = Size.square(100);

    test('draws its segments at its usual thickness by default', () {
      const painter = SegmentRingPainter(
        lit: 0.5,
        color: _red,
        trackColor: _faintRed,
      );

      expect(
        (Canvas canvas) => painter.paint(canvas, size),
        paints..arc(strokeWidth: 6),
      );
    });

    test('draws its segments weight times as thick', () {
      const painter = SegmentRingPainter(
        lit: 0.5,
        color: _red,
        trackColor: _faintRed,
        weight: 1.5,
      );

      expect(
        (Canvas canvas) => painter.paint(canvas, size),
        paints..arc(strokeWidth: 9),
      );
    });

    test('repaints when its weight changes', () {
      const light = SegmentRingPainter(
        lit: 0.5,
        color: _red,
        trackColor: _faintRed,
      );
      const heavy = SegmentRingPainter(
        lit: 0.5,
        color: _red,
        trackColor: _faintRed,
        weight: 1.5,
      );

      expect(heavy.shouldRepaint(light), isTrue);
    });
  });

  group('SegmentRingPainter.live', () {
    test('lights as much of the ring as its listenable says', () {
      final lit = ValueNotifier<double>(0.25);
      addTearDown(lit.dispose);
      final painter = SegmentRingPainter.live(
        lit: lit,
        color: _red,
        trackColor: _faintRed,
      );

      expect(painter.lit, 0.25);
      lit.value = 0.75;
      expect(painter.lit, 0.75);
    });

    test('asks to repaint, without a rebuild, when the listenable changes', () {
      final lit = ValueNotifier<double>(1);
      addTearDown(lit.dispose);
      final painter = SegmentRingPainter.live(
        lit: lit,
        color: _red,
        trackColor: _faintRed,
      );
      var repaints = 0;
      painter.addListener(() => repaints++);

      lit.value = 0.99;

      expect(repaints, 1);
    });

    test('repaints as its glow pulse and burst move', () {
      final lit = ValueNotifier<double>(0.5);
      final glow = ValueNotifier<double>(0);
      final burst = ValueNotifier<double>(0);
      addTearDown(lit.dispose);
      addTearDown(glow.dispose);
      addTearDown(burst.dispose);
      final painter = SegmentRingPainter.live(
        lit: lit,
        color: _red,
        trackColor: _faintRed,
        glow: glow,
        burst: burst,
      );
      var repaints = 0;
      painter.addListener(() => repaints++);

      glow.value = 0.5;
      burst.value = 0.5;

      expect(repaints, 2);
      expect(painter.glow, 0.5);
      expect(painter.burst, 0.5);
    });

    test('has no glow and no burst unless given them', () {
      final lit = ValueNotifier<double>(0.5);
      addTearDown(lit.dispose);
      final painter = SegmentRingPainter.live(
        lit: lit,
        color: _red,
        trackColor: _faintRed,
      );

      expect(painter.glow, isNull);
      expect(painter.burst, 1);
    });

    test('is not repainted by a rebuild with the same listenable', () {
      final lit = ValueNotifier<double>(1);
      addTearDown(lit.dispose);
      SegmentRingPainter build() =>
          SegmentRingPainter.live(lit: lit, color: _red, trackColor: _faintRed);

      expect(build().shouldRepaint(build()), isFalse);
    });

    test('is repainted when it swaps to a fixed ring', () {
      final lit = ValueNotifier<double>(0);
      addTearDown(lit.dispose);
      final live = SegmentRingPainter.live(
        lit: lit,
        color: _red,
        trackColor: _faintRed,
      );
      const fixed = SegmentRingPainter(
        lit: 0,
        color: _red,
        trackColor: _faintRed,
      );

      expect(fixed.shouldRepaint(live), isTrue);
      expect(live.shouldRepaint(fixed), isTrue);
    });
  });

  test('rejects a lit fraction outside 0 to 1', () {
    expect(
      () => SegmentRingPainter(lit: 1.1, color: _red, trackColor: _faintRed),
      throwsAssertionError,
    );
  });
}
