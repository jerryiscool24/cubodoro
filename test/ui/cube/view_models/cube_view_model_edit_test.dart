import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// Opening the face editor from the cube (#21): a long-press on a duration
/// face that is not running opens its editor; saving updates the cube.
void main() {
  late FakeClock clock;
  late CubeViewModel viewModel;

  /// The 5-minute face, which a left flip from the Clock face lands on.
  final fiveMinutes = Face.defaults.first;

  setUp(() {
    clock = FakeClock(testNow);
    viewModel = CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(emptyPrefs())),
      haptics: FakeHaptics(),
      clock: clock,
      notifications: FakeNotifications(),
      alerts: FakeAlerts(),
      settingsRepository: SettingsRepository(
        database: deviceDatabase(emptyPrefs()),
      ),
      sessionRepository: SessionRepository(
        database: deviceDatabase(memoryPrefs()),
        clock: clock,
      ),
    );
  });

  /// A widget test that disposes the view model at the end of [body].
  void testEdit(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  Future<void> flip(WidgetTester tester, FlipDirection direction) async {
    viewModel.flip(direction);
    await tester.pumpUntilCubeRests(viewModel);
  }

  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  testEdit('a long-press on an arming duration face opens its editor', (
    tester,
  ) async {
    await flip(tester, FlipDirection.left);

    viewModel.longPress();

    expect(viewModel.editing, FaceSlot.first);
    expect(
      viewModel.timer,
      const TimerIdle(),
      reason: 'editing cancels the arm, so no session starts underneath',
    );
  });

  testEdit('a long-press on the Clock face does not open an editor', (
    tester,
  ) async {
    viewModel.longPress();

    expect(viewModel.editing, isNull);
  });

  testEdit('a long-press on a running face does not open an editor', (
    tester,
  ) async {
    await flip(tester, FlipDirection.left);
    await elapse(tester, TimerArming.duration);
    expect(viewModel.timer, isA<TimerRunning>());

    viewModel.longPress();

    expect(viewModel.editing, isNull);
    expect(viewModel.timer, isA<TimerRunning>());
  });

  testEdit('a long-press on a paused face does not open an editor', (
    tester,
  ) async {
    await flip(tester, FlipDirection.left);
    await elapse(tester, TimerArming.duration);
    viewModel
      ..togglePause()
      ..longPress();

    expect(viewModel.editing, isNull);
  });

  testEdit('the cube does not turn while the editor is open', (tester) async {
    await flip(tester, FlipDirection.left);
    viewModel
      ..longPress()
      ..dragStart(cubeSize: 200)
      ..dragUpdate(const Offset(0, -150))
      ..dragEnd(Offset.zero)
      ..flip(FlipDirection.up);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.activeFace, FaceSlot.first);
    expect(viewModel.dragProgress, 0);
  });

  testEdit('saving shows the saved face and arms it afresh', (tester) async {
    await flip(tester, FlipDirection.left);
    viewModel.longPress();
    final saved = fiveMinutes.copyWith(minutes: 7, label: 'Stretch');

    viewModel.finishEditing(saved);

    expect(viewModel.editing, isNull);
    expect(viewModel.faceIn(FaceSlot.first), saved);
    expect(
      viewModel.timer,
      isA<TimerArming>().having((t) => t.face, 'face', saved),
    );
  });

  testEdit('cancelling keeps the face and arms it afresh', (tester) async {
    await flip(tester, FlipDirection.left);
    viewModel
      ..longPress()
      ..finishEditing();

    expect(viewModel.editing, isNull);
    expect(viewModel.faceIn(FaceSlot.first), fiveMinutes);
    expect(viewModel.timer, isA<TimerArming>());
  });

  testEdit('a face that had finished is left idle after editing', (
    tester,
  ) async {
    await flip(tester, FlipDirection.left);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, fiveMinutes.duration);
    expect(viewModel.timer, isA<TimerFinished>());
    await tester.pumpUntilCubeRests(viewModel);

    viewModel
      ..longPress()
      ..finishEditing();

    expect(viewModel.timer, const TimerIdle());
  });
}
