import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/plan_session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/helpers.dart';

/// The daily goal follows today's plan, and focus rounds count toward the
/// current task (#51); the current task and its session N of M show while
/// focusing (#55).
///
/// Time moves only when a test advances the [FakeClock]. Nothing sleeps.
void main() {
  late FakeClock clock;
  late SharedPreferencesAsync prefs;
  late TaskRepository tasks;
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
    planRepository: PlanRepository(database: deviceDatabase(prefs)),
    planChanged: tasks.changed,
  );

  /// The session log the view model writes to.
  SessionRepository log() =>
      SessionRepository(database: deviceDatabase(prefs), clock: clock);

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
    tasks = TaskRepository(database: deviceDatabase(prefs), clock: clock);
  });

  /// Plans tasks estimated at [estimates] for today, in order.
  Future<void> plan(List<int> estimates) async {
    for (final (i, estimate) in estimates.indexed) {
      await tasks.addTask(testNow, title: 'Task ${i + 1}', estimate: estimate);
    }
  }

  /// A widget test over a fresh view model, built after [setUpPlan] and
  /// disposed at the end of [body].
  void testPlan(
    String description,
    WidgetTesterCallback body, {
    List<int> estimates = const [],
  }) {
    testWidgets(description, (tester) async {
      await plan(estimates);
      viewModel = build();
      try {
        await tester.pump();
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

  Future<void> runToEnd(WidgetTester tester) async {
    await elapse(tester, TimerArming.duration);
    await elapse(tester, viewModel.timer.face!.duration);
    expect(viewModel.timer, isA<TimerFinished>());
    await tester.pump();
  }

  /// Runs the 25-minute focus face to its end.
  Future<void> completeFocus(WidgetTester tester) async {
    await flip(tester, FlipDirection.up);
    expect(viewModel.activeFace, FaceSlot.third);
    await runToEnd(tester);
  }

  group('the daily goal', () {
    testPlan('is the fixed goal with no plan', (tester) async {
      expect(viewModel.today.goal, 8);
    });

    testPlan('is the sum of the estimates with a plan', (tester) async {
      expect(viewModel.today.goal, 5);
    }, estimates: [2, 3]);

    testPlan('follows an estimate as it changes', (tester) async {
      final second = (await PlanRepository(
        database: deviceDatabase(prefs),
      ).planOn(testNow)).tasks[1];
      await tasks.saveTask(second.copyWith(estimate: 4));
      await tester.pump();

      expect(viewModel.today.goal, 6);
    }, estimates: [2, 3]);

    testPlan('set in settings changes the fallback, not the planned goal', (
      tester,
    ) async {
      await viewModel.today.setGoal(10);
      await tester.pump();

      expect(viewModel.today.fixedGoal, 10);
      expect(viewModel.today.goal, 5);
    }, estimates: [2, 3]);
  });

  group('the session log', () {
    testPlan('gives a completed focus round the current task', (tester) async {
      await completeFocus(tester);

      final [record] = await log().recordsRead(testNow);
      final [first, ...] = (await PlanRepository(
        database: deviceDatabase(prefs),
      ).planOn(testNow)).tasks;
      expect(record.taskId, first.id);
      expect(viewModel.today.roundsToday, 1);
    }, estimates: [2, 3]);

    testPlan('gives a break no task', (tester) async {
      await flip(tester, FlipDirection.left);
      await runToEnd(tester);

      final [record] = await log().recordsRead(testNow);
      expect(record.taskId, isNull);
    }, estimates: [2, 3]);

    testPlan('gives a focus round no task with no plan', (tester) async {
      await completeFocus(tester);

      final [record] = await log().recordsRead(testNow);
      expect(record.taskId, isNull);
    });
  });

  group('the current task', () {
    testPlan('is the first task of the plan, in its first session', (
      tester,
    ) async {
      expect(viewModel.today.currentTask?.title, 'Task 1');
      expect(viewModel.today.session, const PlanSession(number: 1, of: 2));
    }, estimates: [2, 3]);

    testPlan('moves on a session once a focus round is done', (tester) async {
      await completeFocus(tester);

      expect(viewModel.today.currentTask?.title, 'Task 1');
      expect(viewModel.today.session, const PlanSession(number: 2, of: 2));
    }, estimates: [2, 3]);

    testPlan('is none with no plan', (tester) async {
      expect(viewModel.today.currentTask, isNull);
      expect(viewModel.today.session, isNull);
    });
  });
}
