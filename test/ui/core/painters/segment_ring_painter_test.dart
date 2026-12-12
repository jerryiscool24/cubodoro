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

  test('rejects a lit fraction outside 0 to 1', () {
    expect(
      () => SegmentRingPainter(lit: 1.1, color: _red, trackColor: _faintRed),
      throwsAssertionError,
    );
  });
}
