import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/check_in/view_models/check_in_view_model.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/helpers.dart';

/// The focus check-in (#56): when a focus session ends with a current task,
/// the cube asks `Done with [task]?` and holds the roll to the break until
/// it is answered or 10 seconds pass on the [FakeClock].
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
    taskRepository: tasks,
    planChanged: tasks.changed,
  );

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
    tasks = TaskRepository(database: deviceDatabase(prefs), clock: clock);
  });

  /// Plans [titles] for today, in order, each estimated at two sessions.
  Future<void> plan(List<String> titles) async {
    for (final title in titles) {
      await tasks.addTask(testNow, title: title, estimate: 2);
    }
  }

  /// A widget test over a fresh view model with [titles] planned, disposed
  /// at the end of [body].
  void testCheckIn(
    String description,
    WidgetTesterCallback body, {
    List<String> titles = const ['Write report', 'Email Sam'],
  }) {
    testWidgets(description, (tester) async {
      await plan(titles);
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

  /// Runs the 25-minute focus face to its end and lets the finish's hop
  /// and any roll come to rest.
  Future<void> finishFocus(WidgetTester tester) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 25));
    expect(viewModel.timer, isA<TimerFinished>());
    await tester.pumpUntilCubeRests(viewModel);
  }

  testCheckIn('a focus finish with a plan asks about the current task and '
      'holds the roll', (tester) async {
    await finishFocus(tester);

    expect(viewModel.checkIn?.task.title, 'Write report');
    expect(viewModel.checkIn?.kind, CheckInKind.afterFocus);
    expect(viewModel.activeFace, FaceSlot.third);
  });

  testCheckIn('Done marks the task done, makes the next task current, then '
      'rolls to the break', (tester) async {
    await finishFocus(tester);

    viewModel.answerCheckIn(CheckInAnswer.moveOn);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn, isNull);
    expect(viewModel.currentTask?.title, 'Email Sam');
    final [first, ...] = (await PlanRepository(
      database: deviceDatabase(prefs),
    ).planOn(testNow)).tasks;
    expect(first.status, TaskStatus.done);
    expect(viewModel.activeFace, FaceSlot.first);
  });
  testCheckIn('Keep going keeps the task current, then rolls to the break', (
    tester,
  ) async {
    await finishFocus(tester);

    viewModel.answerCheckIn(CheckInAnswer.stay);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn, isNull);
    expect(viewModel.currentTask?.title, 'Write report');
    expect(viewModel.planSession, (number: 2, of: 2));
    expect(viewModel.activeFace, FaceSlot.first);
  });

  testCheckIn('no answer within 10 seconds counts as Keep going', (
    tester,
  ) async {
    await finishFocus(tester);

    await elapse(tester, const Duration(seconds: 9));
    expect(viewModel.checkIn, isNotNull, reason: 'still in time at 9 s');

    await elapse(tester, const Duration(seconds: 1));
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn, isNull);
    expect(viewModel.currentTask?.title, 'Write report');
    expect(viewModel.activeFace, FaceSlot.first);
  });

  testCheckIn('no plan asks nothing and rolls at once', (tester) async {
    await finishFocus(tester);

    expect(viewModel.checkIn, isNull);
    expect(viewModel.activeFace, FaceSlot.first);
  }, titles: []);

  testCheckIn('every task done asks nothing and rolls at once', (tester) async {
    await finishFocus(tester);
    viewModel.answerCheckIn(CheckInAnswer.moveOn);
    await tester.pumpUntilCubeRests(viewModel);
    expect(viewModel.currentTask, isNull);

    await finishFocus(tester);

    expect(viewModel.checkIn, isNull);
    expect(viewModel.activeFace, FaceSlot.first);
  }, titles: ['Write report']);

  testCheckIn('stopping a focus session on the Clock face asks nothing', (
    tester,
  ) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 10));

    await goTo(tester, FaceSlot.clock);

    expect(viewModel.checkIn, isNull);
    expect(viewModel.currentTask?.title, 'Write report');
  });

  testCheckIn('a break finish asks nothing', (tester) async {
    await goTo(tester, FaceSlot.first);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 5));
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn, isNull);
  });

  testCheckIn('with auto cycle off still asks, and stays put once answered', (
    tester,
  ) async {
    await viewModel.setAutoCycle(false);

    await finishFocus(tester);
    expect(viewModel.checkIn?.task.title, 'Write report');

    viewModel.answerCheckIn(CheckInAnswer.moveOn);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.currentTask?.title, 'Email Sam');
    expect(viewModel.activeFace, FaceSlot.third);
  });

  testCheckIn('the session is logged against the task before the check-in', (
    tester,
  ) async {
    int? roundsWhenAsked;
    void watch() {
      if (viewModel.checkIn != null) roundsWhenAsked ??= viewModel.roundsToday;
    }

    viewModel.addListener(watch);
    await finishFocus(tester);
    viewModel.removeListener(watch);

    expect(roundsWhenAsked, 1);
    final [record] = await SessionRepository(
      database: deviceDatabase(prefs),
      clock: clock,
    ).recordsOn(testNow);
    expect(record.taskId, viewModel.checkIn?.task.id);
  });

  testCheckIn('a session that ended in the background is asked about on '
      'return while still in time', (tester) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    viewModel.appLifecycleChanged(AppLifecycleState.paused);

    clock.advance(const Duration(minutes: 25, seconds: 5));
    viewModel.appLifecycleChanged(AppLifecycleState.resumed);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn?.task.title, 'Write report');
    expect(viewModel.activeFace, FaceSlot.third);
  });

  testCheckIn('a session that ended in the background over 10 seconds ago '
      'asks nothing and rolls', (tester) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    viewModel.appLifecycleChanged(AppLifecycleState.paused);

    clock.advance(const Duration(minutes: 26));
    viewModel.appLifecycleChanged(AppLifecycleState.resumed);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn, isNull);
    expect(viewModel.currentTask?.title, 'Write report');
    expect(viewModel.activeFace, FaceSlot.first);
  });
}
