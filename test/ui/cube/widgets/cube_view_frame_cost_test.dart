import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// Per-frame cost of the cube (#13): while it turns, only the faces'
/// transforms change, so their content must not be rebuilt or repainted.
void main() {
  /// Touches the cube and drags it far enough to lock and show a second face.
  Future<TestGesture> startTurning(WidgetTester tester) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CubeView)),
    );
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    return gesture;
  }

  /// Counts rebuilds of the faces already on screen while [body] runs.
  Future<int> countFaceRebuilds(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
    final faces = tester.elementList(find.byType(FaceWidget)).toSet();
    expect(faces, isNotEmpty);
    var rebuilds = 0;
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, _) {
      if (faces.contains(element)) rebuilds++;
    };
    try {
      await body();
    } finally {
      debugOnRebuildDirtyWidget = previous;
    }
    return rebuilds;
  }

  testWidgets('dragging the cube does not rebuild any face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    final gesture = await startTurning(tester);

    final rebuilds = await countFaceRebuilds(tester, () async {
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump();
      }
    });

    expect(rebuilds, 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the snap and squash do not rebuild any face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    final gesture = await startTurning(tester);
    await gesture.moveBy(const Offset(0, -100));
    await tester.pump();

    final rebuilds = await countFaceRebuilds(tester, () async {
      await gesture.up();
      // Frames of the snap and squash, stopping before the cube lands so the
      // landed faces' new upright turn is not counted.
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    });

    expect(rebuilds, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('dragging the cube does not repaint any face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    final gesture = await startTurning(tester);
    final boundaries = [
      for (final face in tester.renderObjectList(find.byType(FaceWidget)))
        _nearestRepaintBoundary(face),
    ];
    expect(boundaries, hasLength(2), reason: 'front and incoming face');
    for (final boundary in boundaries) {
      boundary.debugResetMetrics();
    }

    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump();
    }

    for (final boundary in boundaries) {
      expect(
        boundary.debugSymmetricPaintCount,
        0,
        reason: 'face content repainted along with its turning parent',
      );
      expect(
        boundary.debugAsymmetricPaintCount,
        greaterThan(0),
        reason: 'the cube around the face should have repainted',
      );
    }
    await gesture.up();
    await tester.pumpAndSettle();
  });
}

/// The repaint boundary that owns [face]'s layer. It must sit inside the
/// face's own 3D transform, so the turn moves the layer without repainting
/// the face; the whole cube's boundary, above the transforms, does not count.
RenderRepaintBoundary _nearestRepaintBoundary(RenderObject face) {
  RenderObject? node = face;
  while (node != null && node is! RenderRepaintBoundary) {
    if (node is RenderTransform) {
      fail('no repaint boundary between the face and its 3D transform');
    }
    node = node.parent;
  }
  return node! as RenderRepaintBoundary;
}
