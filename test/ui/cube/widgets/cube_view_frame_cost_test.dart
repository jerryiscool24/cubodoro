import 'dart:async';
import 'dart:convert';

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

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

  /// Drags [gesture] a little further, one frame per move, [frames] times.
  Future<void> dragFrames(
    WidgetTester tester,
    TestGesture gesture, {
    int frames = 5,
  }) async {
    for (var i = 0; i < frames; i++) {
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump();
    }
  }

  Future<void> release(WidgetTester tester, TestGesture gesture) async {
    await gesture.up();
    await tester.pumpUntilCubeRests();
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

    final rebuilds = await countFaceRebuilds(
      tester,
      () => dragFrames(tester, gesture),
    );

    expect(rebuilds, 0);
    await release(tester, gesture);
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
        await tester.pump(_frame);
      }
    });

    expect(rebuilds, 0);
    await tester.pumpUntilCubeRests();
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

    await dragFrames(tester, gesture);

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
    await release(tester, gesture);
  });

  testWidgets('faces loaded after the cube is built still show', (
    tester,
  ) async {
    // Storage answers only once a face is already on screen mid-turn, so the
    // reused face must still pick up its stored label.
    final stored = Completer<String?>();
    final prefs = emptyPrefs();
    when(() => prefs.getString(FacesRepository.storageKey))
        .thenAnswer((_) => stored.future);
    final focus = Face.defaults.firstWhere((face) => face.minutes == 25);
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);
    final gesture = await startTurning(tester);
    expect(find.text('25'), findsOneWidget);

    stored.complete(
      jsonEncode([
        {
          'slot': focus.slot.name,
          'minutes': 25,
          'label': 'Deep',
          'ringColor': focus.ringColor,
          'kind': focus.kind.name,
        },
      ]),
    );
    // One pump delivers the stored faces to the view model, the next draws.
    await tester.pump();
    await tester.pump();

    expect(find.text('Deep'), findsOneWidget);
    expect(find.text('25'), findsNothing);
    await release(tester, gesture);
  });
}

/// One frame at 60 fps.
const _frame = Duration(milliseconds: 16);

/// The repaint boundary that owns [face]'s layer. It must sit inside the
/// face's own 3D transform, so the turn moves the layer without repainting
/// the face; the whole cube's boundary, above the transforms, does not count.
RenderRepaintBoundary _nearestRepaintBoundary(RenderObject face) {
  for (RenderObject? node = face; node != null; node = node.parent) {
    if (node is RenderRepaintBoundary) return node;
    if (node is RenderTransform) break;
  }
  fail('no repaint boundary between the face and its 3D transform');
}
