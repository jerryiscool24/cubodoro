import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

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

  /// Drags by ([dx], [dy]) logical px in one movement and releases.
  void swipe(double dx, double dy) {
    viewModel
      ..dragStart()
      ..dragUpdate(dx, dy)
      ..dragEnd();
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
      swipe(0, -40);
      await pumpEventQueue();

      expect(viewModel.activeFace, FaceSlot.third);
      expect(landed, [FaceSlot.third]);
    });

    test('follows the dominant axis of a diagonal drag', () async {
      swipe(40, -15);
      await pumpEventQueue();

      expect(viewModel.activeFace, FaceSlot.second);
      expect(landed, [FaceSlot.second]);
    });

    test('adds up all movement since the drag started', () {
      viewModel
        ..dragStart()
        ..dragUpdate(-8, 0)
        ..dragUpdate(-8, 0)
        ..dragEnd();

      expect(viewModel.activeFace, FaceSlot.first);
    });

    test('notifies listeners when it flips', () {
      var notified = 0;
      viewModel.addListener(() => notified++);

      swipe(0, 40);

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
}
