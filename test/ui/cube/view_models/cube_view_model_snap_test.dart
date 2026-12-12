import 'dart:math' as math;

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The cube's edge in these tests: half an edge, 100 px of drag, turns it a
/// quarter-turn.
const _cubeSize = 200.0;

/// The cube view model's snap and squash once a swipe is released.
void main() {
  late CubeViewModel viewModel;
  late List<FaceSlot> landed;
  late FakeHaptics haptics;
  final models = <CubeViewModel>[];

  CubeViewModel build({
    MockSharedPreferencesAsync? prefs,
    CubeMotion motion = CubeMotion.standard,
  }) {
    final model = CubeViewModel(
      facesRepository: FacesRepository(
        database: deviceDatabase(prefs ?? emptyPrefs()),
      ),
      haptics: haptics,
      clock: FakeClock(testNow),
      notifications: FakeNotifications(),
      alerts: FakeAlerts(),
      settingsRepository: SettingsRepository(
        database: deviceDatabase(emptyPrefs()),
      ),
      sessionRepository: SessionRepository(
        database: deviceDatabase(memoryPrefs()),
        clock: FakeClock(testNow),
      ),
      motion: motion,
    );
    models.add(model);
    return model;
  }

  /// A widget test that disposes the view models it built at the end of
  /// [body]: a face the cube lands on stays armed, and its ticker would
  /// otherwise count as an animation left running.
  void testCube(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        for (final model in models) {
          model.dispose();
        }
        models.clear();
      }
    });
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

  group('the snap', () {
    testCube('lands only once the spring settles, with one haptic tick', (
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

      await tester.pumpUntilCubeRests(viewModel);
      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
      expect(haptics.lightTicks, 1);
    });

    testCube('ignores gestures until the snap and squash finish', (
      tester,
    ) async {
      swipe(0, -50);
      await tester.pump();
      expect(viewModel.acceptsInput, isFalse);

      swipe(-120, 0);
      viewModel.flip(FlipDirection.down);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
      expect(haptics.lightTicks, 1);
      expect(viewModel.acceptsInput, isTrue);
    });

    testCube('a drag begun during the snap stays ignored after it', (
      tester,
    ) async {
      swipe(0, -50);
      viewModel.dragStart(cubeSize: _cubeSize);
      await tester.pumpUntilCubeRests(viewModel);

      viewModel
        ..dragUpdate(const Offset(-120, 0))
        ..dragEnd(Offset.zero);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.third);
    });

    testCube('overshoots the face before settling', (tester) async {
      swipe(0, -50);
      var furthest = 0.0;
      viewModel.addListener(
        () => furthest = math.max(furthest, viewModel.dragProgress),
      );
      await tester.pumpUntilCubeRests(viewModel);

      expect(furthest, greaterThan(1));
    });

    testCube('squashes the landed cube along the flip, then restores it', (
      tester,
    ) async {
      swipe(0, -50);
      final scales = <({double x, double y})>[];
      viewModel.addListener(() => scales.add(viewModel.squashScale));
      await tester.pumpUntilCubeRests(viewModel);

      final squashed = scales.reduce((a, b) => a.y < b.y ? a : b);
      expect(squashed.y, closeTo(0.96, 0.005));
      expect(squashed.x, closeTo(1.04, 0.005));
      expect(viewModel.squashScale, (x: 1.0, y: 1.0));
    });

    testCube('a sideways flip squashes across the screen', (tester) async {
      swipe(120, 0);
      final scales = <({double x, double y})>[];
      viewModel.addListener(() => scales.add(viewModel.squashScale));
      await tester.pumpUntilCubeRests(viewModel);

      final squashed = scales.reduce((a, b) => a.x < b.x ? a : b);
      expect(squashed.x, closeTo(0.96, 0.005));
      expect(squashed.y, closeTo(1.04, 0.005));
    });

    testCube('springs back with the same spring, without landing', (
      tester,
    ) async {
      swipe(0, -40); // 26%
      expect(viewModel.acceptsInput, isFalse);
      var nearest = 1.0;
      viewModel.addListener(
        () => nearest = math.min(nearest, viewModel.dragProgress),
      );
      await tester.pumpUntilCubeRests(viewModel);

      expect(nearest, lessThan(0), reason: 'overshoots rest');
      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
      expect(landed, isEmpty);
      expect(haptics.lightTicks, 0);
      expect(viewModel.acceptsInput, isTrue);
    });

    testCube('flip animates a quarter-turn and lands', (tester) async {
      viewModel.flip(FlipDirection.left);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.first);
      expect(landed, [FaceSlot.first]);
      expect(haptics.lightTicks, 1);
    });

    testCube('takes its timing from the motion profile it is given', (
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
        finishDuration: Duration(milliseconds: 600),
        hop: 0.06,
      );
      viewModel = build(motion: slow);

      swipe(0, -50);
      await frames(tester, const Duration(seconds: 2));
      expect(viewModel.activeFace, FaceSlot.third);
      expect(viewModel.acceptsInput, isFalse, reason: 'still squashing');

      await frames(tester, const Duration(seconds: 1));
      expect(viewModel.acceptsInput, isTrue);
    });
  });
}
