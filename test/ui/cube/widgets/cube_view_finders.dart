import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

// Shared by the cube screen's widget tests.

/// The Clock face's label.
const clockLabel = 'Clock';

/// The label each face shows: the Clock face, then the default durations.
const List<String> allFaceLabels = [clockLabel, '5', '15', '25', '45', '60'];

/// Drags the cube by [by] and waits for it to come to rest.
Future<void> swipe(WidgetTester tester, Offset by) async {
  await tester.drag(find.byType(CubeView), by);
  await tester.pumpUntilCubeRests();
}

/// Fails unless [label] is the only face label on screen.
void expectFrontFace(String label) {
  for (final other in allFaceLabels) {
    expect(
      find.text(other),
      other == label ? findsOneWidget : findsNothing,
      reason: 'front face should be "$label"',
    );
  }
}

/// The digits shown on the face labelled [label].
String digitsOn(WidgetTester tester, String label) {
  final digits = tester.widget<CustomPaint>(
    find.descendant(
      of: find.ancestor(
        of: find.text(label),
        matching: find.byType(FaceWidget),
      ),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is SevenSegmentPainter,
      ),
    ),
  );
  return (digits.painter! as SevenSegmentPainter).text;
}

/// The ring painted on the face labelled [label].
SegmentRingPainter ringOn(WidgetTester tester, String label) {
  final ring = tester.widget<CustomPaint>(
    find.descendant(
      of: find.ancestor(
        of: find.text(label),
        matching: find.byType(FaceWidget),
      ),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is SegmentRingPainter,
      ),
    ),
  );
  return ring.painter! as SegmentRingPainter;
}
