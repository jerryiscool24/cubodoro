import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

/// The cube's edge in these tests: a quarter-turn is 157 px of drag.
const _cubeSize = 200.0;

void main() {
  late CubeViewModel viewModel;
  late List<FaceSlot> landed;

  CubeViewModel build({MockSharedPreferencesAsync? prefs}) {
    final model = CubeViewModel(
      facesRepository: FacesRepository(prefs: prefs ?? emptyPrefs()),
    );
    addTearDown(model.dispose);
    return model;
  }

  /// Drags by ([dx], [dy]) logical px in one movement and releases, with
  /// the finger moving at ([vx], [vy]) px/s.
  void swipe(double dx, double dy, {double vx = 0, double vy = 0}) {
    viewModel
      ..dragStart(cubeSize: _cubeSize)
      ..dragUpdate(dx, dy)
      ..dragEnd(vx, vy);
  }

  setUp(() {
    viewModel = build();
    landed = [];
    viewModel.landed.listen(landed.add);
  });

  test('starts on the Clock face', () {
    expect(viewModel.activeFace, FaceSlot.clock);
  });

  test('shows the faces from the repository', () async {
    final prefs = MockSharedPreferencesAsync();
    when(() => prefs.getString(any())).thenAnswer(
      (_) async =>
          '[{"slot":"third","minutes":30,"label":"Deep work", '
          '"ringColor":4278190335,"kind":"focus"}]',
    );
    final model = build(prefs: prefs);

    await pumpEventQueue();

    expect(model.faceIn(FaceSlot.third)?.label, 'Deep work');
    expect(model.faceIn(FaceSlot.first), Face.defaults.first);
    expect(model.faceIn(FaceSlot.clock), isNull);
  });

  group('a swipe', () {
    test('up flips to the bottom face and announces the landing', () async {
      swipe(0, -60);
      await pumpEventQueue();

      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
    });

    test('follows the dominant axis of a diagonal drag', () async {
      swipe(60, -15);
      await pumpEventQueue();

      expect(viewModel.activeFace, FaceSlot.second);
      expect(landed, [FaceSlot.second]);
    });

    test('adds up all movement since the drag started', () {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(-30, 0)
        ..dragUpdate(-30, 0)
        ..dragEnd();

      expect(viewModel.activeFace, FaceSlot.first);
    });

    test('notifies listeners when it flips', () {
      var notified = 0;
      viewModel.addListener(() => notified++);

      swipe(0, 60);

      expect(viewModel.activeFace, FaceSlot.fourth);
      expect(notified, greaterThan(0));
    });

    test('shorter than the direction lock does nothing', () async {
      swipe(8, -8);
      await pumpEventQueue();

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(landed, isEmpty);
    });
  });

  group('while dragging', () {
    test('does not turn until the finger moves the lock distance', () {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(8, 6);

      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
    });

    test('locks to the dominant axis after 12 px and ignores the other', () {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(10, 5);
      expect(viewModel.dragDirection, isNull, reason: 'moved 11.2 px');

      viewModel.dragUpdate(1, 0);
      expect(viewModel.dragDirection, FlipDirection.right);
      final locked = viewModel.dragProgress;

      viewModel.dragUpdate(0, 80);
      expect(viewModel.dragDirection, FlipDirection.right);
      expect(viewModel.dragProgress, locked);
    });

    test('turns 1:1 with the finger along the locked axis', () {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(0, -31.4);
      expect(viewModel.dragDirection, FlipDirection.up);
      expect(viewModel.dragProgress, closeTo(0.2, 0.001));

      viewModel.dragUpdate(0, -31.4);
      expect(viewModel.dragProgress, closeTo(0.4, 0.001));
    });

    test('caps the turn at a quarter-turn', () {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(-500, 0);

      expect(viewModel.dragDirection, FlipDirection.left);
      expect(viewModel.dragProgress, 1);
    });

    test('turns the other way when the finger crosses back', () {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(40, 0)
        ..dragUpdate(-60, 0);

      expect(viewModel.dragDirection, FlipDirection.left);
      expect(viewModel.dragProgress, closeTo(20 / 157.08, 0.001));
    });

    test('notifies listeners as the cube turns', () {
      var notified = 0;
      viewModel
        ..addListener(() => notified++)
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(20, 0)
        ..dragUpdate(20, 0);

      expect(notified, 2);
    });
  });

  group('on release', () {
    test('past 30% of a quarter-turn flips', () {
      swipe(0, -50); // 32%

      expect(viewModel.activeFace, FaceSlot.third);
      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
    });

    test('short of 30% of a quarter-turn springs back', () async {
      swipe(0, -44); // 28%
      await pumpEventQueue();

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
      expect(viewModel.dragProgress, 0);
      expect(landed, isEmpty);
    });

    test('a fast fling flips however short the drag', () async {
      swipe(20, 0, vx: 1200);
      await pumpEventQueue();

      expect(viewModel.activeFace, FaceSlot.second);
      expect(landed, [FaceSlot.second]);
    });

    test('a fling only counts along the locked axis', () {
      swipe(20, 0, vy: -1200);

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    test('flinging back against the drag springs back', () {
      swipe(0, 100, vy: -1200);

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    test('a slow short drag springs back', () {
      swipe(-20, 0, vx: -300);

      expect(viewModel.activeFace, FaceSlot.clock);
    });

    test('a cancelled drag returns to rest without flipping', () {
      viewModel
        ..dragStart(cubeSize: _cubeSize)
        ..dragUpdate(0, -120)
        ..dragCancel();

      expect(viewModel.activeFace, FaceSlot.clock);
      expect(viewModel.dragDirection, isNull);
    });
  });
}
