import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// Auto cycle (#19): a finished focus session rolls the cube to a break
/// face, the short one after most rounds and the long one after every 4th.
///
/// Time moves only when a test advances the [FakeClock]; frames are pumped
/// so the view model's ticker and the roll animation can run.
void main() {
  late FakeClock clock;
  late MockSharedPreferencesAsync prefs;
  late CubeViewModel viewModel;

  setUp(() {
    clock = FakeClock(testNow);
    prefs = emptyPrefs();
  });

  /// A widget test over a fresh view model, disposed at the end of [body].
  void testAutoCycle(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      viewModel = CubeViewModel(
        facesRepository: FacesRepository(prefs: prefs),
        haptics: FakeHaptics(),
        clock: clock,
        notifications: FakeNotifications(),
        alerts: FakeAlerts(),
        settingsRepository: SettingsRepository(prefs: prefs),
      );
      try {
        await tester.pump();
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  /// Moves the clock on by [duration] and pumps a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Flips the cube by hand until [slot] is in front.
  Future<void> goTo(WidgetTester tester, FaceSlot slot) async {
    for (final direction in viewModel.orientation.flipsToFront(slot)) {
      viewModel.flip(direction);
      await tester.pumpUntilCubeRests(viewModel);
    }
  }

  /// Runs one focus round on the 25-minute face to its end, then lets any
  /// roll come to rest.
  Future<void> finishFocusRound(WidgetTester tester) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 25));
    await tester.pumpUntilCubeRests(viewModel);
  }

  testAutoCycle('rolls to the short break face after a focus round', (
    tester,
  ) async {
    await finishFocusRound(tester);

    expect(viewModel.activeFace, FaceSlot.first);
    expect(viewModel.timer, isA<TimerArming>());
    expect(viewModel.timer.face?.slot, FaceSlot.first);
  });
}
