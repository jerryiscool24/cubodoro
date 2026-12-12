import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

/// Auto cycle (#19): a finished focus session rolls the cube to a break
/// face, the short one after most rounds and the long one after every 4th.
///
/// Time moves only when a test advances the [FakeClock]; frames are pumped
/// so the view model's ticker and the roll animation can run.
void main() {
  late FakeClock clock;
  late MockSharedPreferencesAsync prefs;
  late FakeHaptics haptics;
  late CubeViewModel viewModel;

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
    haptics = FakeHaptics();
  });

  /// A view model over [prefs], loading faces and settings from it.
  CubeViewModel build() => CubeViewModel(
    facesRepository: FacesRepository(database: deviceDatabase(prefs)),
    haptics: haptics,
    clock: clock,
    notifications: FakeNotifications(),
    alerts: FakeAlerts(),
    settingsRepository: SettingsRepository(database: deviceDatabase(prefs)),
    sessionRepository: SessionRepository(
      database: deviceDatabase(memoryPrefs()),
      clock: clock,
    ),
  );

  /// Relaunches with a fresh view model, as after a restart.
  Future<void> relaunch(WidgetTester tester) async {
    viewModel.dispose();
    viewModel = build();
    await tester.pump();
  }

  /// A widget test over a fresh view model, disposed at the end of [body].
  void testAutoCycle(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      viewModel = build();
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

  testAutoCycle('rolls to the long break face after the 4th focus round', (
    tester,
  ) async {
    for (var round = 1; round <= 3; round++) {
      await finishFocusRound(tester);
      expect(viewModel.activeFace, FaceSlot.first, reason: 'round $round');
    }

    await finishFocusRound(tester);

    expect(viewModel.activeFace, FaceSlot.second);
    expect(viewModel.timer.face?.slot, FaceSlot.second);
  });

  testAutoCycle('counts afresh after a long break', (tester) async {
    for (var round = 1; round <= 4; round++) {
      await finishFocusRound(tester);
    }

    await finishFocusRound(tester);

    expect(viewModel.activeFace, FaceSlot.first);
  });

  testAutoCycle('counts afresh at local midnight', (tester) async {
    clock.setTo(DateTime(2026, 12, 12, 22));
    for (var round = 1; round <= 3; round++) {
      await finishFocusRound(tester);
    }
    clock.setTo(DateTime(2026, 12, 13, 0, 30));

    await finishFocusRound(tester);

    expect(viewModel.activeFace, FaceSlot.first);
  });

  testAutoCycle('does not count a stopped focus session', (tester) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 10));
    viewModel.flip(FlipDirection.down);
    await tester.pumpUntilCubeRests(viewModel);
    for (var round = 1; round <= 3; round++) {
      await finishFocusRound(tester);
    }

    await finishFocusRound(tester);

    expect(viewModel.activeFace, FaceSlot.second);
  });

  testAutoCycle('leaves the cube on the break face when a break finishes', (
    tester,
  ) async {
    await finishFocusRound(tester);

    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 5));
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.activeFace, FaceSlot.first);
    expect(viewModel.timer, isA<TimerFinished>());
  });

  group('with auto cycle off', () {
    testAutoCycle('as stored, leaves the cube on the focus face', (
      tester,
    ) async {
      await SettingsRepository(database: deviceDatabase(prefs))
          .saveAutoCycle(false);
      await relaunch(tester);
      expect(viewModel.autoCycle, isFalse);

      await finishFocusRound(tester);

      expect(viewModel.activeFace, FaceSlot.third);
      expect(viewModel.timer, isA<TimerFinished>());
    });

    testAutoCycle('when turned off, stores it and leaves the cube in place', (
      tester,
    ) async {
      await viewModel.setAutoCycle(false);
      await finishFocusRound(tester);

      final stored = SettingsRepository(database: deviceDatabase(prefs));
      expect(await stored.loadAutoCycle(), isFalse);
      expect(viewModel.activeFace, FaceSlot.third);
    });
  });

  group('with custom faces', () {
    /// Stores [json] as the faces, before the view model loads them.
    void storeFaces(String json) =>
        when(() => prefs.getString('faces')).thenAnswer((_) async => json);

    String face(String slot, int minutes, String kind) =>
        '{"slot":"$slot","minutes":$minutes,"label":"$minutes",'
        '"ringColor":4278190335,"kind":"$kind"}';

    setUp(() {
      storeFaces(
        '[${face('first', 10, 'focus')},${face('second', 15, 'breakTime')},'
        '${face('fifth', 30, 'breakTime')}]',
      );
    });

    testAutoCycle('rolls to the shortest break face', (tester) async {
      await finishFocusRound(tester);

      expect(viewModel.activeFace, FaceSlot.second);
    });

    testAutoCycle('rolls to the longest break face after the 4th round', (
      tester,
    ) async {
      for (var round = 1; round <= 4; round++) {
        await finishFocusRound(tester);
      }

      expect(viewModel.activeFace, FaceSlot.fifth);
      expect(viewModel.timer.face?.slot, FaceSlot.fifth);
    });

    testAutoCycle('does not roll when there is no break face', (tester) async {
      // A device whose Phase 1 faces were these.
      prefs = memoryPrefs();
      storeFaces(
        '[${face('first', 10, 'focus')},${face('second', 15, 'focus')}]',
      );
      await relaunch(tester);

      await finishFocusRound(tester);

      expect(viewModel.activeFace, FaceSlot.third);
      expect(viewModel.timer, isA<TimerFinished>());
    });

    testAutoCycle('rolls two quarter-turns to a break face on the far side, '
        'landing, arming and ticking only where it ends', (tester) async {
      // A device whose Phase 1 faces were these.
      prefs = memoryPrefs();
      storeFaces(
        '[${face('first', 10, 'focus')},${face('second', 15, 'focus')},'
        '${face('fourth', 20, 'breakTime')}]',
      );
      await relaunch(tester);
      await goTo(tester, FaceSlot.third);
      final landings = <FaceSlot>[];
      viewModel.landed.listen(landings.add);
      final armed = <FaceSlot?>[];
      viewModel.addListener(() {
        if (viewModel.timer case TimerArming(:final face)) armed.add(face.slot);
      });

      final ticksBefore = haptics.lightTicks;

      await finishFocusRound(tester);

      expect(landings, [FaceSlot.fourth]);
      expect(haptics.lightTicks - ticksBefore, 1);
      expect(armed.toSet(), {FaceSlot.fourth});
      expect(viewModel.timer.face?.slot, FaceSlot.fourth);
    });
  });
}
