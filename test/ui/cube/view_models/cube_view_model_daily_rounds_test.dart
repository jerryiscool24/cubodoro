import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

/// Today's focus rounds in the cube view model (#20): each completed focus
/// round counts toward the daily goal shown on the Clock face; stopped
/// sessions and breaks don't, and the count starts again at midnight.
///
/// Time moves only when a test advances the [FakeClock]; frames are pumped
/// so the view model's ticker can look at it. Nothing sleeps.
void main() {
  late FakeClock clock;
  late MockSharedPreferencesAsync prefs;
  late CubeViewModel viewModel;

  CubeViewModel build() => CubeViewModel(
    facesRepository: FacesRepository(database: deviceDatabase(prefs)),
    haptics: FakeHaptics(),
    clock: clock,
    notifications: FakeNotifications(),
    alerts: FakeAlerts(),
    settingsRepository: SettingsRepository(database: deviceDatabase(prefs)),
    sessionRepository: SessionRepository(
      database: deviceDatabase(prefs),
      clock: clock,
    ),
  );

  /// The session log the view model writes to.
  SessionRepository log() =>
      SessionRepository(database: deviceDatabase(prefs), clock: clock);

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
  });

  /// A widget test over a fresh view model, disposed at the end of [body] so
  /// its ticker is not left running past the test.
  ///
  /// The view model is built inside the test, where the test controls time,
  /// so its loads from the database finish there.
  void testRounds(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      viewModel = build();
      try {
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  /// Flips in [direction] and lets the snap and squash finish, without
  /// moving the clock.
  Future<void> flip(WidgetTester tester, FlipDirection direction) async {
    viewModel.flip(direction);
    await tester.pumpUntilCubeRests(viewModel);
  }

  /// Moves the clock on by [duration] and pumps a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Lets the active face's arm and then its whole session run out.
  Future<void> runToEnd(WidgetTester tester) async {
    await elapse(tester, TimerArming.duration);
    await elapse(tester, viewModel.timer.face!.duration);
    expect(viewModel.timer, isA<TimerFinished>());
  }

  /// Flips from the Clock face to the 25-minute focus face.
  Future<void> flipToFocus(WidgetTester tester) async {
    await flip(tester, FlipDirection.up);
    expect(viewModel.activeFace, FaceSlot.third);
  }

  testRounds('the daily goal defaults to 8', (tester) async {
    await tester.pump();

    expect(viewModel.today.goal, 8);
  });

  testRounds('starts with the rounds stored for today', (tester) async {
    viewModel.dispose();
    prefs = memoryPrefs({
      Phase1Keys.dailyStats: '{"date":"2026-12-12","rounds":3}',
    });
    viewModel = build();
    await tester.pump();

    expect(viewModel.today.roundsToday, 3);
  });

  testRounds('a completed focus round counts and is stored', (tester) async {
    await flipToFocus(tester);
    await runToEnd(tester);
    await tester.pump();

    expect(viewModel.today.roundsToday, 1);
    expect(
      await log().completedFocusRoundsToday(),
      1,
      reason: 'the count survives a restart',
    );
  });

  testRounds('the count persists across a restart', (tester) async {
    await flipToFocus(tester);
    await runToEnd(tester);
    await tester.pump();

    viewModel.dispose();
    viewModel = build();
    await tester.pump();

    expect(viewModel.today.roundsToday, 1);
  });

  testRounds('a finished session counts only once', (tester) async {
    await flipToFocus(tester);
    await runToEnd(tester);
    await elapse(tester, const Duration(minutes: 1));
    viewModel.togglePause();
    await tester.pump();

    expect(viewModel.today.roundsToday, 1);
  });

  testRounds('a completed break does not count', (tester) async {
    await flip(tester, FlipDirection.left);
    expect(viewModel.activeFace, FaceSlot.first);
    await runToEnd(tester);
    await tester.pump();

    expect(viewModel.today.roundsToday, 0);
  });

  testRounds('a stopped focus session does not count', (tester) async {
    await flipToFocus(tester);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 20));
    await flip(tester, FlipDirection.down);
    await tester.pump();

    expect(viewModel.today.roundsToday, 0);
    verifyNever(() => prefs.setString(any(), any()));
  });

  testRounds('the count reads 0 once the clock passes midnight', (
    tester,
  ) async {
    clock.setTo(DateTime(2026, 12, 12, 23));
    await flipToFocus(tester);
    await runToEnd(tester);
    await tester.pump();
    expect(viewModel.today.roundsToday, 1);

    clock.setTo(DateTime(2026, 12, 13, 0, 1));

    expect(viewModel.today.roundsToday, 0);
  });

  group('the session log', () {
    testRounds('records a completed focus session once', (tester) async {
      await flipToFocus(tester);
      final start = clock.now().add(TimerArming.duration);
      await runToEnd(tester);
      await elapse(tester, const Duration(minutes: 1));
      await tester.pump();

      expect(await log().recordsRead(testNow), [
        SessionRecord(
          slot: FaceSlot.third,
          kind: FaceKind.focus,
          startedAt: start,
          endedAt: start.add(const Duration(minutes: 25)),
          planned: const Duration(minutes: 25),
          outcome: SessionOutcome.completed,
        ),
      ]);
    });

    testRounds('records a completed break', (tester) async {
      await flip(tester, FlipDirection.left);
      await runToEnd(tester);
      await tester.pump();

      final [record] = await log().recordsRead(testNow);
      expect(
        (record.slot, record.kind, record.outcome),
        (FaceSlot.first, FaceKind.breakTime, SessionOutcome.completed),
      );
    });

    testRounds('records a session stopped by a flip, when it stopped', (
      tester,
    ) async {
      await flipToFocus(tester);
      final start = clock.now().add(TimerArming.duration);
      await elapse(tester, TimerArming.duration);
      await elapse(tester, const Duration(minutes: 20));
      final stoppedAt = clock.now();
      await flip(tester, FlipDirection.down);
      await tester.pump();

      expect(await log().recordsRead(testNow), [
        SessionRecord(
          slot: FaceSlot.third,
          kind: FaceKind.focus,
          startedAt: start,
          endedAt: stoppedAt,
          planned: const Duration(minutes: 25),
          outcome: SessionOutcome.stopped,
        ),
      ]);
    });

    testRounds('records nothing for an arm cancelled before it ran', (
      tester,
    ) async {
      await flipToFocus(tester);
      await flip(tester, FlipDirection.down);
      await tester.pump();

      expect(await log().recordsRead(testNow), isEmpty);
    });
  });
}
