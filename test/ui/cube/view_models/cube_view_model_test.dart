import 'dart:math' as math;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

/// The cube's edge in these tests: half an edge, 100 px of drag, turns it a
/// quarter-turn.
const _cubeSize = 200.0;

void main() {
  late CubeViewModel viewModel;
  late List<FaceSlot> landed;
  late FakeHaptics haptics;

  CubeViewModel build({MockSharedPreferencesAsync? prefs}) {
    final model = CubeViewModel(
      facesRepository: FacesRepository(prefs: prefs ?? emptyPrefs()),
      haptics: haptics,
    );
    addTearDown(model.dispose);
    return model;
  }

  /// Drags by ([dx], [dy]) logical px in one movement and releases, with
  /// the finger moving at ([vx], [vy]) px/s.
  void swipe(double dx, double dy, {double vx = 0, double vy = 0}) {
    viewModel
      ..dragStart(cubeSize: _cubeSize)
      ..dragUpdate(Offset(dx, dy))
      ..dragEnd(Offset(vx, vy));
  }

  /// Runs [duration] of 60 Hz frames.
  Future<void> frames(WidgetTester tester, Duration duration) async {
    const frame = Duration(microseconds: 16667);
    for (var t = Duration.zero; t < duration; t += frame) {
      await tester.pump(frame);
    }
  }

  setUp(() {
    haptics = FakeHaptics();
    viewModel = build();
    landed = [];
    viewModel.landed.listen(landed.add);
  });

  testWidgets('starts on the Clock face', (tester) async {
    expect(viewModel.activeFace, FaceSlot.clock);
  });

  testWidgets('turns each face upright for when it lands', (tester) async {
    expect(viewModel.uprightQuarterTurns(FaceSlot.third), 0);

    viewModel.flip(FlipDirection.left);
    await tester.pumpAndSettle();

    // With the first face in front, the bottom face (third) lies on its
    // side: a quarter-turn makes it read upright once it rolls up.
    expect(viewModel.uprightQuarterTurns(FaceSlot.first), 0);
    expect(viewModel.uprightQuarterTurns(FaceSlot.third), 1);
  });

  testWidgets('shows the faces from the repository', (tester) async {
    final prefs = MockSharedPreferencesAsync();
    when(() => prefs.getString(any())).thenAnswer(
      (_) async =>
          '[{"slot":"third","minutes":30,"label":"Deep work", '
          '"ringColor":4278190335,"kind":"focus"}]',
    );
    final model = build(prefs: prefs);

    await tester.pump();

    expect(model.faceIn(FaceSlot.third)?.label, 'Deep work');
    expect(model.faceIn(FaceSlot.first), Face.defaults.first);
    expect(model.faceIn(FaceSlot.clock), isNull);
  });

  group('a swipe', () {
    testWidgets('up flips to the bottom face and announces the landing', (
      tester,
    ) async {
      swipe(0, -60);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
    });

    testWidgets('follows the dominant axis of a diagonal drag', (tester) async {
      swipe(60, -15);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.second);
      expect(landed, [FaceSlot.second]);
    });

    testWidgets('adds up all movement since the drag started', (tester) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(-30, 0))
        ..dragUpdate(const Offset(-30, 0))
        ..dragEnd(Offset.zero);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.first);
    });

    testWidgets('notifies listeners when it flips', (tester) async {
      var notified = 0;
      viewModel.addListener(() => notified++);

      swipe(0, 60);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.fourth);
      expect(notified, greaterThan(0));
    });

    testWidgets('shorter than the direction lock does nothing', (tester) async {
      swipe(8, -8);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(landed, isEmpty);
    });
  });

  group('while dragging', () {
    testWidgets('does not turn until the finger moves the lock distance', (
      tester,
    ) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(8, 6));

      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
    });

    testWidgets(
      'locks to the dominant axis after 12 px and ignores the other',
      (tester) async {
        viewModel
          ..dragStart(cubeSize: _cubeSize)
          ..dragUpdate(const Offset(10, 5));
        expect(viewModel.dragDirection, isNull, reason: 'moved 11.2 px');

        viewModel.dragUpdate(const Offset(1, 0));
        expect(viewModel.dragDirection, FlipDirection.right);
        final locked = viewModel.dragProgress;

        viewModel.dragUpdate(const Offset(0, 80));
        expect(viewModel.dragDirection, FlipDirection.right);
        expect(viewModel.dragProgress, locked);
      },
    );

    testWidgets('keeps the front face under the finger', (tester) async {
      // Turned 30°, the front face's centre moves sin(30°) of half an edge.
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(0, -25))
        ..dragUpdate(const Offset(0, -25));
      expect(viewModel.dragDirection, FlipDirection.up);
      expect(viewModel.dragProgress, closeTo(1 / 3, 0.001));

      viewModel.dragUpdate(const Offset(0, -50));
      expect(viewModel.dragProgress, 1, reason: 'the finger reached the edge');
    });

    testWidgets('caps the turn at a quarter-turn', (tester) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(-500, 0));

      expect(viewModel.dragDirection, FlipDirection.left);
      expect(viewModel.dragProgress, 1);
    });

    testWidgets('turns the other way when the finger crosses back', (
      tester,
    ) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(40, 0))
        ..dragUpdate(const Offset(-60, 0));

      expect(viewModel.dragDirection, FlipDirection.left);
      // asin(20 / 100) is 11.5°.
      expect(viewModel.dragProgress, closeTo(0.1282, 0.001));
    });

    testWidgets('notifies listeners as the cube turns', (tester) async {
      var notified = 0;
      viewModel
        ..addListener(() => notified++)
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(20, 0))
        ..dragUpdate(const Offset(20, 0));

      expect(notified, 2);
    });
  });

  group('on release', () {
    testWidgets('past 30% of a quarter-turn flips', (tester) async {
      swipe(0, -50); // 33%
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.third);
      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
    });

    testWidgets('short of 30% of a quarter-turn springs back', (tester) async {
      swipe(0, -44); // 29%
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
      expect(landed, isEmpty);
    });

    testWidgets('a fast fling flips however short the drag', (tester) async {
      swipe(20, 0, vx: 1200);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.second);
      expect(landed, [FaceSlot.second]);
    });

    testWidgets('a fling only counts along the locked axis', (tester) async {
      swipe(20, 0, vy: -1200);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    testWidgets('flinging back against the drag springs back', (tester) async {
      swipe(0, 100, vy: -1200);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    testWidgets('a slow short drag springs back', (tester) async {
      swipe(-20, 0, vx: -300);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    testWidgets('a cancelled drag returns to rest without flipping', (
      tester,
    ) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(0, -120))
        ..dragCancel();
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
    });
  });

  group('the snap', () {
    testWidgets('lands only once the spring settles, with one haptic tick', (
      tester,
    ) async {
      swipe(0, -50);

      expect(viewModel.activeFace, FaceSlot.clock, reason: 'still snapping');
      expect(landed, isEmpty);
      expect(haptics.lightTicks, 0);

      await tester.pump(); // The snap's first frame.
      await tester.pump(const Duration(milliseconds: 100));
      expect(viewModel.dragDirection, FlipDirection.up);
      expect(viewModel.dragProgress, greaterThan(0.32));
      expect(viewModel.activeFace, FaceSlot.clock);

      await tester.pumpAndSettle();
      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
      expect(haptics.lightTicks, 1);
    });

    testWidgets('ignores gestures until the snap and squash finish', (
      tester,
    ) async {
      swipe(0, -50);
      await tester.pump();
      expect(viewModel.acceptsInput, isFalse);

      swipe(-120, 0);
      viewModel.flip(FlipDirection.down);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
      expect(haptics.lightTicks, 1);
      expect(viewModel.acceptsInput, isTrue);
    });

    testWidgets('a drag begun during the snap stays ignored after it', (
      tester,
    ) async {
      swipe(0, -50);
      viewModel.dragStart(cubeSize: _cubeSize);
      await tester.pumpAndSettle();

      viewModel
        ..dragUpdate(const Offset(-120, 0))
        ..dragEnd(Offset.zero);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.third);
    });

    testWidgets('overshoots the face before settling', (tester) async {
      swipe(0, -50);
      var furthest = 0.0;
      viewModel.addListener(
        () => furthest = math.max(furthest, viewModel.dragProgress),
      );
      await tester.pumpAndSettle();

      expect(furthest, greaterThan(1));
    });

    testWidgets('squashes the landed cube along the flip, then restores it', (
      tester,
    ) async {
      swipe(0, -50);
      final scales = <({double x, double y})>[];
      viewModel.addListener(() => scales.add(viewModel.squashScale));
      await tester.pumpAndSettle();

      final squashed = scales.reduce((a, b) => a.y < b.y ? a : b);
      expect(squashed.y, closeTo(0.96, 0.005));
      expect(squashed.x, closeTo(1.04, 0.005));
      expect(viewModel.squashScale, (x: 1.0, y: 1.0));
    });

    testWidgets('a sideways flip squashes across the screen', (tester) async {
      swipe(120, 0);
      final scales = <({double x, double y})>[];
      viewModel.addListener(() => scales.add(viewModel.squashScale));
      await tester.pumpAndSettle();

      final squashed = scales.reduce((a, b) => a.x < b.x ? a : b);
      expect(squashed.x, closeTo(0.96, 0.005));
      expect(squashed.y, closeTo(1.04, 0.005));
    });

    testWidgets('springs back with the same spring, without landing', (
      tester,
    ) async {
      swipe(0, -40); // 26%
      expect(viewModel.acceptsInput, isFalse);
      var nearest = 1.0;
      viewModel.addListener(
        () => nearest = math.min(nearest, viewModel.dragProgress),
      );
      await tester.pumpAndSettle();

      expect(nearest, lessThan(0), reason: 'overshoots rest');
      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
      expect(landed, isEmpty);
      expect(haptics.lightTicks, 0);
      expect(viewModel.acceptsInput, isTrue);
    });

    testWidgets('flip animates a quarter-turn and lands', (tester) async {
      viewModel.flip(FlipDirection.left);
      await tester.pumpAndSettle();

      expect(viewModel.activeFace, FaceSlot.first);
      expect(landed, [FaceSlot.first]);
      expect(haptics.lightTicks, 1);
    });

    testWidgets('takes its timing from the motion profile it is given', (
      tester,
    ) async {
      const slow = CubeMotion(
        stiffness: 300,
        dampingRatio: 0.6,
        settleDistance: 0.01,
        settleSpeed: 0.2,
        maxSnapSpeed: 6,
        snapDuration: Duration(milliseconds: 450),
        squashDuration: Duration(seconds: 2),
        squash: 0.04,
      );
      viewModel = CubeViewModel(
        facesRepository: FacesRepository(prefs: emptyPrefs()),
        haptics: haptics,
        motion: slow,
      );
      addTearDown(viewModel.dispose);

      swipe(0, -50);
      await frames(tester, const Duration(seconds: 2));
      expect(viewModel.activeFace, FaceSlot.third);
      expect(viewModel.acceptsInput, isFalse, reason: 'still squashing');

      await frames(tester, const Duration(seconds: 1));
      expect(viewModel.acceptsInput, isTrue);
    });
  });
}
