import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Segment.litFor', () {
    // The standard seven-segment table: a top, b top-right, c bottom-right,
    // d bottom, e bottom-left, f top-left, g middle.
    const table = {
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

    for (final MapEntry(key: digit, value: segments) in table.entries) {
      test('lights $segments for $digit', () {
        expect(
          Segment.litFor(digit).map((segment) => segment.name).join(),
          segments,
        );
      });
    }

    test('rejects anything that is not a digit', () {
      expect(() => Segment.litFor('x'), throwsArgumentError);
    });
  });

  group('SevenSegmentPainter.shouldRepaint', () {
    const painter = SevenSegmentPainter(
      text: '25:00',
      color: Color(0xFF000000),
      offColor: Color(0x11000000),
    );

    test('is false for an equal painter', () {
      const same = SevenSegmentPainter(
        text: '25:00',
        color: Color(0xFF000000),
        offColor: Color(0x11000000),
      );
      expect(same.shouldRepaint(painter), isFalse);
    });

    test('is true when the text changes', () {
      const next = SevenSegmentPainter(
        text: '24:59',
        color: Color(0xFF000000),
        offColor: Color(0x11000000),
      );
      expect(next.shouldRepaint(painter), isTrue);
    });

    test('is true when either colour changes', () {
      const lit = SevenSegmentPainter(
        text: '25:00',
        color: Color(0xFFFFFFFF),
        offColor: Color(0x11000000),
      );
      const off = SevenSegmentPainter(
        text: '25:00',
        color: Color(0xFF000000),
        offColor: Color(0x11FFFFFF),
      );
      expect(lit.shouldRepaint(painter), isTrue);
      expect(off.shouldRepaint(painter), isTrue);
    });
  });
}
