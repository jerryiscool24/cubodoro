import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/models/check_in_answer.dart';
import 'package:cubodoro/domain/models/check_in_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/plan_session.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/helpers.dart';

/// The focus check-in (#56): when a focus session ends with a current task,
/// the cube asks `Done with [task]?` and holds the roll to the break until
/// it is answered or 10 seconds pass on the [FakeClock].
///
/// The break check-in (#57): when a break ends with a current task, the
/// cube asks `Back to [task]?`; Switch task makes the next open task
/// current, wrapping to the first.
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

    expect(viewModel.checkIn.pending?.task.title, 'Write report');
    expect(viewModel.checkIn.pending?.kind, CheckInKind.afterFocus);
    expect(viewModel.activeFace, FaceSlot.third);
  });

  testCheckIn('Done marks the task done, makes the next task current, then '
      'rolls to the break', (tester) async {
    await finishFocus(tester);

    viewModel.checkIn.answer(CheckInAnswer.moveOn);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.today.currentTask?.title, 'Email Sam');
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

    viewModel.checkIn.answer(CheckInAnswer.stay);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.today.currentTask?.title, 'Write report');
    expect(viewModel.today.session, const PlanSession(number: 2, of: 2));
    expect(viewModel.activeFace, FaceSlot.first);
  });

  testCheckIn('no answer within 10 seconds counts as Keep going', (
    tester,
  ) async {
    await finishFocus(tester);

    await elapse(tester, const Duration(seconds: 9));
    expect(
      viewModel.checkIn.pending,
      isNotNull,
      reason: 'still in time at 9 s',
    );

    await elapse(tester, const Duration(seconds: 1));
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.today.currentTask?.title, 'Write report');
    expect(viewModel.activeFace, FaceSlot.first);
  });

  testCheckIn('no plan asks nothing and rolls at once', (tester) async {
    await finishFocus(tester);

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.activeFace, FaceSlot.first);
  }, titles: []);

  testCheckIn('every task done asks nothing and rolls at once', (tester) async {
    await finishFocus(tester);
    viewModel.checkIn.answer(CheckInAnswer.moveOn);
    await tester.pumpUntilCubeRests(viewModel);
    expect(viewModel.today.currentTask, isNull);

    await finishFocus(tester);

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.activeFace, FaceSlot.first);
  }, titles: ['Write report']);

  testCheckIn('stopping a focus session on the Clock face asks nothing', (
    tester,
  ) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 10));

    await goTo(tester, FaceSlot.clock);

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.today.currentTask?.title, 'Write report');
  });

  testCheckIn('with auto cycle off still asks, and stays put once answered', (
    tester,
  ) async {
    await viewModel.setAutoCycle(false);

    await finishFocus(tester);
    expect(viewModel.checkIn.pending?.task.title, 'Write report');

    viewModel.checkIn.answer(CheckInAnswer.moveOn);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.today.currentTask?.title, 'Email Sam');
    expect(viewModel.activeFace, FaceSlot.third);
  });

  testCheckIn('starting another session counts as Keep going and takes the '
      'question away', (tester) async {
    await viewModel.setAutoCycle(false);
    await finishFocus(tester);
    expect(viewModel.checkIn.pending, isNotNull);

    await goTo(tester, FaceSlot.first);

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.timer, isA<TimerArming>());
    expect(viewModel.today.currentTask?.title, 'Write report');
  });

  testCheckIn('the session is logged against the task before the check-in', (
    tester,
  ) async {
    int? roundsWhenAsked;
    void watch() {
      if (viewModel.checkIn.pending != null) {
        roundsWhenAsked ??= viewModel.today.roundsToday;
      }
    }

    viewModel.checkIn.addListener(watch);
    await finishFocus(tester);
    viewModel.checkIn.removeListener(watch);

    expect(roundsWhenAsked, 1);
    final [record] = await SessionRepository(
      database: deviceDatabase(prefs),
      clock: clock,
    ).recordsRead(testNow);
    expect(record.taskId, viewModel.checkIn.pending?.task.id);
  });

  testCheckIn('a session that ended in the background is asked about on '
      'return while still in time', (tester) async {
    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);
    viewModel.appLifecycleChanged(AppLifecycleState.paused);

    clock.advance(const Duration(minutes: 25, seconds: 5));
    viewModel.appLifecycleChanged(AppLifecycleState.resumed);
    await tester.pumpUntilCubeRests(viewModel);

    expect(viewModel.checkIn.pending?.task.title, 'Write report');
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

    expect(viewModel.checkIn.pending, isNull);
    expect(viewModel.today.currentTask?.title, 'Write report');
    expect(viewModel.activeFace, FaceSlot.first);
  });

  /// Runs a fresh 5-minute break to its end and lets the finish's hop
  /// come to rest. It starts from the Clock face, so a break face already
  /// in front (after a roll or an earlier break) is armed again.
  Future<void> finishBreak(WidgetTester tester) async {
    await goTo(tester, FaceSlot.clock);
    await goTo(tester, FaceSlot.first);
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 5));
    expect(viewModel.timer, isA<TimerFinished>());
    await tester.pumpUntilCubeRests(viewModel);
  }

  /// The titles of today's open tasks, by order, as stored.
  Future<List<String>> openTitles() async => [
    for (final task in (await PlanRepository(
      database: deviceDatabase(prefs),
    ).planOn(testNow)).tasks)
      if (task.status == TaskStatus.open) task.title,
  ];

  group('when a break ends', () {
    const titles = ['Write report', 'Email Sam', 'Plan sprint'];

    testCheckIn('asks to go back to the current task', (tester) async {
      await finishBreak(tester);

      expect(viewModel.checkIn.pending?.kind, CheckInKind.afterBreak);
      expect(viewModel.checkIn.pending?.task.title, 'Write report');
      expect(viewModel.activeFace, FaceSlot.first, reason: 'no roll');
    }, titles: titles);

    testCheckIn('Continue keeps the task current', (tester) async {
      await finishBreak(tester);

      viewModel.checkIn.answer(CheckInAnswer.stay);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.checkIn.pending, isNull);
      expect(viewModel.today.currentTask?.title, 'Write report');
      expect(await openTitles(), titles);
    }, titles: titles);

    testCheckIn('no answer within 10 seconds counts as Continue', (
      tester,
    ) async {
      await finishBreak(tester);

      await elapse(tester, const Duration(seconds: 9));
      expect(
        viewModel.checkIn.pending,
        isNotNull,
        reason: 'still in time at 9 s',
      );

      await elapse(tester, const Duration(seconds: 1));
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.checkIn.pending, isNull);
      expect(viewModel.today.currentTask?.title, 'Write report');
      expect(await openTitles(), titles);
    }, titles: titles);

    testCheckIn('Switch task makes the next open task current by moving it '
        'first', (tester) async {
      await finishBreak(tester);

      viewModel.checkIn.answer(CheckInAnswer.moveOn);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.checkIn.pending, isNull);
      expect(viewModel.today.currentTask?.title, 'Email Sam');
      expect(await openTitles(), ['Email Sam', 'Plan sprint', 'Write report']);
    }, titles: titles);

    testCheckIn('Switch task advances through every open task and wraps to '
        'the first', (tester) async {
      final current = <String?>[];
      for (var i = 0; i < 3; i++) {
        await finishBreak(tester);
        viewModel.checkIn.answer(CheckInAnswer.moveOn);
        await tester.pumpUntilCubeRests(viewModel);
        current.add(viewModel.today.currentTask?.title);
      }

      expect(current, ['Email Sam', 'Plan sprint', 'Write report']);
    }, titles: titles);

    testCheckIn('Switch task skips tasks already done', (tester) async {
      await finishFocus(tester);
      viewModel.checkIn.answer(CheckInAnswer.moveOn);
      await tester.pumpUntilCubeRests(viewModel);
      expect(viewModel.today.currentTask?.title, 'Email Sam');

      await finishBreak(tester);
      viewModel.checkIn.answer(CheckInAnswer.moveOn);
      await tester.pumpUntilCubeRests(viewModel);
      expect(viewModel.today.currentTask?.title, 'Plan sprint');

      await finishBreak(tester);
      viewModel.checkIn.answer(CheckInAnswer.moveOn);
      await tester.pumpUntilCubeRests(viewModel);
      expect(viewModel.today.currentTask?.title, 'Email Sam');
    }, titles: titles);

    testCheckIn('with one open task, Switch task acts as Continue', (
      tester,
    ) async {
      await finishBreak(tester);

      viewModel.checkIn.answer(CheckInAnswer.moveOn);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.checkIn.pending, isNull);
      expect(viewModel.today.currentTask?.title, 'Write report');
      expect(await openTitles(), ['Write report']);
    }, titles: ['Write report']);

    testCheckIn('no plan asks nothing', (tester) async {
      await finishBreak(tester);

      expect(viewModel.checkIn.pending, isNull);
    }, titles: []);

    testCheckIn('every task done asks nothing', (tester) async {
      await finishFocus(tester);
      viewModel.checkIn.answer(CheckInAnswer.moveOn);
      await tester.pumpUntilCubeRests(viewModel);
      expect(viewModel.today.currentTask, isNull);

      await finishBreak(tester);

      expect(viewModel.checkIn.pending, isNull);
    }, titles: ['Write report']);

    testCheckIn('starting the next focus counts as Continue and takes the '
        'question away', (tester) async {
      await finishBreak(tester);
      expect(viewModel.checkIn.pending, isNotNull);

      await goTo(tester, FaceSlot.clock);
      await goTo(tester, FaceSlot.third);
      await tester.pumpUntilCubeRests(viewModel);

      expect(viewModel.checkIn.pending, isNull);
      viewModel.checkIn.answer(CheckInAnswer.moveOn);
      await tester.pumpUntilCubeRests(viewModel);
      expect(viewModel.today.currentTask?.title, 'Write report');
      expect(await openTitles(), titles);

      await elapse(tester, TimerArming.duration);
      await elapse(tester, const Duration(minutes: 25));
      await tester.pumpUntilCubeRests(viewModel);
      final records = await SessionRepository(
        database: deviceDatabase(prefs),
        clock: clock,
      ).recordsRead(testNow);
      final focus = records.lastWhere((record) => record.taskId != null);
      expect(focus.taskId, viewModel.checkIn.pending?.task.id);
      expect(viewModel.checkIn.pending?.task.title, 'Write report');
    }, titles: titles);

    testCheckIn('stopping a break on the Clock face asks nothing', (
      tester,
    ) async {
      await goTo(tester, FaceSlot.first);
      await elapse(tester, TimerArming.duration);
      await elapse(tester, const Duration(minutes: 2));

      await goTo(tester, FaceSlot.clock);

      expect(viewModel.checkIn.pending, isNull);
    }, titles: titles);
  });
}
