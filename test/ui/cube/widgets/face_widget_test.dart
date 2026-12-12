import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = 200.0;

/// On a 200 px face the corners round off 16 px (8%) and the ring is 4 px
/// (2%) wide: a label must stay at least 20 px in from every edge.
const _clearance = 20.0;

void main() {
  Future<void> pumpFace(WidgetTester tester, String label) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Center(
        child: SizedBox.square(
          dimension: _size,
          child: FaceWidget(
            label: label,
            size: _size,
            ringColor: const Color(0xFFEF5350),
          ),
        ),
      ),
    ),
  );

  testWidgets('a short label is centred on the face', (tester) async {
    await pumpFace(tester, '25');

    final face = tester.getRect(find.byType(FaceWidget));
    final text = tester.getRect(find.text('25'));
    expect(text.center.dx, closeTo(face.center.dx, 0.5));
    expect(text.center.dy, closeTo(face.center.dy, 0.5));
  });

  testWidgets('a long label shrinks to stay inside the ring and corners', (
    tester,
  ) async {
    const label = 'An unreasonably long label for one face';
    await pumpFace(tester, label);

    final inside = tester.getRect(find.byType(FaceWidget)).deflate(_clearance);
    final text = tester.getRect(find.text(label));
    expect(text.left, greaterThanOrEqualTo(inside.left));
    expect(text.right, lessThanOrEqualTo(inside.right));
    expect(text.top, greaterThanOrEqualTo(inside.top));
    expect(text.bottom, lessThanOrEqualTo(inside.bottom));
    expect(text.center.dx, closeTo(inside.center.dx, 0.5));
    expect(tester.takeException(), isNull);
  });
}
