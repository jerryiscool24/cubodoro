import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The cube's edge in these tests: half an edge, 100 px of drag, turns it a
/// quarter-turn.
const _cubeSize = 200.0;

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

  setUp(() {
    haptics = FakeHaptics();
    viewModel = build();
    landed = [];
    viewModel.landed.listen(landed.add);
  });

  testCube('starts on the Clock face', (tester) async {
    expect(viewModel.activeFace, FaceSlot.clock);
  });

  testCube('turns each face upright for when it lands', (tester) async {
    expect(viewModel.uprightQuarterTurns(FaceSlot.third), 0);

    viewModel.flip(FlipDirection.left);
    await tester.pumpUntilCubeRests(viewModel);

    // With the first face in front, the bottom face (third) lies on its
    // side: a quarter-turn makes it read upright once it rolls up.
    expect(viewModel.uprightQuarterTurns(FaceSlot.first), 0);
    expect(viewModel.uprightQuarterTurns(FaceSlot.third), 1);
  });

  testCube('shows the faces from the repository', (tester) async {
    final prefs = memoryPrefs({
      Phase1Keys.faces:
          '[{"slot":"third","minutes":30,"label":"Deep work", '
          '"ringColor":4278190335,"kind":"focus"}]',
    });
    final model = build(prefs: prefs);

    await tester.pump();

    expect(model.faceIn(FaceSlot.third)?.label, 'Deep work');
    expect(model.faceIn(FaceSlot.first), Face.defaults.first);
    expect(model.faceIn(FaceSlot.clock), isNull);
  });

  group('a swipe', () {
    testCube('up flips to the bottom face and announces the landing', (
      tester,
    ) async {
      swipe(0, -60);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
    });

    testCube('follows the dominant axis of a diagonal drag', (tester) async {
      swipe(60, -15);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.second);
      expect(landed, [FaceSlot.second]);
    });

    testCube('adds up all movement since the drag started', (tester) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(-30, 0))
        ..dragUpdate(const Offset(-30, 0))
        ..dragEnd(Offset.zero);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.first);
    });

    testCube('notifies listeners when it flips', (tester) async {
      var notified = 0;
      viewModel.addListener(() => notified++);

      swipe(0, 60);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.fourth);
      expect(notified, greaterThan(0));
    });

    testCube('shorter than the direction lock does nothing', (tester) async {
      swipe(8, -8);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(landed, isEmpty);
    });
  });

  group('while dragging', () {
    testCube('does not turn until the finger moves the lock distance', (
      tester,
    ) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(8, 6));

      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
    });

    testCube('locks to the dominant axis after 12 px and ignores the other', (
      tester,
    ) async {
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
    });

    testCube('keeps the front face under the finger', (tester) async {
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

    testCube('caps the turn at a quarter-turn', (tester) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(-500, 0));

      expect(viewModel.dragDirection, FlipDirection.left);
      expect(viewModel.dragProgress, 1);
    });

    testCube('turns the other way when the finger crosses back', (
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

    testCube('notifies listeners as the cube turns', (tester) async {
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
    testCube('past 30% of a quarter-turn flips', (tester) async {
      swipe(0, -50); // 33%
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.third);
      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
    });

    testCube('short of 30% of a quarter-turn springs back', (tester) async {
      swipe(0, -44); // 29%
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
      expect(landed, isEmpty);
    });

    testCube('a fast fling flips however short the drag', (tester) async {
      swipe(20, 0, vx: 1200);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.second);
      expect(landed, [FaceSlot.second]);
    });

    testCube('a fling only counts along the locked axis', (tester) async {
      swipe(20, 0, vy: -1200);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    testCube('flinging back against the drag springs back', (tester) async {
      swipe(0, 100, vy: -1200);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    testCube('a slow short drag springs back', (tester) async {
      swipe(-20, 0, vx: -300);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    testCube('a cancelled drag returns to rest without flipping', (
      tester,
    ) async {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(const Offset(0, -120))
        ..dragCancel();
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
    });
  });
}
