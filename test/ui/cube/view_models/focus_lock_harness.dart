import 'dart:async';

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// A cube view model over a [FakeFocusLock], for the Focus lock tests.
class FocusLockHarness {
  /// The time the view model reads.
  final clock = FakeClock(testNow);

  /// The platform's lock.
  final lock = FakeFocusLock();

  /// The device's notifications.
  final notifications = FakeNotifications();

  /// The preferences that key the device's database.
  final MockSharedPreferencesAsync prefs = memoryPrefs();

  /// Fires when all the app's data was replaced.
  final dataReplaced = StreamController<void>.broadcast();

  /// The view model under test, once [start]ed.
  late final CubeViewModel viewModel;

  /// The settings the view model reads.
  late final settings = SettingsRepository(database: deviceDatabase(prefs));

  late final _sessions = SessionRepository(
    database: deviceDatabase(prefs),
    clock: clock,
  );

  /// Starts the app's view model with Focus lock stored as [on].
  Future<void> start(WidgetTester tester, {bool on = true}) async {
    await tester.runAsync(() async {
      if (on) await settings.saveFocusLock(true);
      viewModel = CubeViewModel(
        facesRepository: FacesRepository(database: deviceDatabase(prefs)),
        haptics: FakeHaptics(),
        clock: clock,
        notifications: notifications,
        alerts: FakeAlerts(),
        settingsRepository: settings,
        sessionRepository: _sessions,
        focusLock: lock,
        dataReplaced: dataReplaced.stream,
      );
    });
    await settle(tester);
  }

  /// Lets storage work, which runs outside fake time, finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  /// Flips in [direction] and lets the cube come to rest.
  Future<void> flip(WidgetTester tester, FlipDirection direction) async {
    viewModel.flip(direction);
    await tester.pumpUntilCubeRests(viewModel);
  }

  /// Moves the clock on by [duration] and pumps a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Runs the 25-minute focus face, up from the Clock face.
  Future<void> startFocus(WidgetTester tester) async {
    await flip(tester, FlipDirection.up);
    await elapse(tester, TimerArming.duration);
  }

  /// Opens the app, runs a locked focus session, then flips to the Clock
  /// face.
  Future<void> leaveFocus(WidgetTester tester) async {
    await start(tester);
    await startFocus(tester);
    await flip(tester, FlipDirection.down);
  }

  /// Lets the session finish and the cube roll to a break, if it does.
  Future<void> finishFocus(WidgetTester tester) async {
    await elapse(tester, const Duration(minutes: 25));
    await settle(tester);
    await tester.pumpUntilCubeRests(viewModel);
    await tester.pumpUntilCubeRests(viewModel);
  }

  /// Flips until the face in [slot] is in front.
  Future<void> flipTo(WidgetTester tester, FaceSlot slot) async {
    for (final direction in viewModel.orientation.flipsToFront(slot)) {
      await flip(tester, direction);
    }
  }

  /// Flips from the 25-minute focus face to another one in one flip, and
  /// returns it.
  Future<Face> flipToAnotherFocusFace(WidgetTester tester) async {
    final now = viewModel.orientation;
    for (final direction in FlipDirection.values) {
      final face = viewModel.faceIn(now.flip(direction).activeFace);
      if (face == null || face.kind != FaceKind.focus) continue;
      await flip(tester, direction);
      return face;
    }
    throw StateError('No focus face is one flip away');
  }

  /// Every session logged today.
  Future<List<SessionRecord>> records(WidgetTester tester) async {
    await settle(tester);
    // Null only if the callback throws, which fails the test anyway.
    return (await tester.runAsync(() => _sessions.recordsRead(clock.now())))!;
  }
}

/// A widget test of a [FocusLockHarness], whose view model is disposed at
/// the end, so its tickers are not left running.
void testFocusLock(
  String description,
  Future<void> Function(WidgetTester tester, FocusLockHarness app) body,
) => testWidgets(description, (tester) async {
  final app = FocusLockHarness();
  try {
    await body(tester, app);
  } finally {
    app.viewModel.dispose();
  }
});
