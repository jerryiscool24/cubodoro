import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/check_in/view_models/check_in_view_model.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/helpers.dart';
import '../../cube/widgets/cube_view_finders.dart';

/// The focus check-in card (#56), through the whole app: when a focus
/// session ends with a plan, a card asks `Done with [task]?` over the cube
/// with Keep going and Done. When a break ends (#57), it asks
/// `Back to [task]?` with Continue and Switch task.
void main() {
  late FakeClock clock;
  late MockSharedPreferencesAsync prefs;

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
  });

  tearDown(
    () => TestWidgetsFlutterBinding.instance.platformDispatcher
        .clearAccessibilityFeaturesTestValue(),
  );

  /// Plans [titles] for today, each estimated at two sessions, in order.
  Future<void> plan(List<String> titles) async {
    final tasks = TaskRepository(database: deviceDatabase(prefs), clock: clock);
    for (final title in titles) {
      await tasks.addTask(testNow, title: title, estimate: 2);
    }
  }

  CubeViewModel viewModelOf(WidgetTester tester) =>
      tester.element(find.byType(CubeView)).read<CubeViewModel>();

  /// Moves the clock on by [duration] and draws a frame.
  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Turns the cube until [slot] is in front.
  Future<void> goTo(WidgetTester tester, FaceSlot slot) async {
    final viewModel = viewModelOf(tester);
    for (final direction in viewModel.orientation.flipsToFront(slot)) {
      viewModel.flip(direction);
      await tester.pumpUntilCubeRests();
    }
  }

  /// Opens the cube and runs the 25-minute focus face to its end.
  Future<void> finishFocus(WidgetTester tester) async {
    await tester.pumpApp(clock: clock, prefs: prefs);
    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');
    await elapse(tester, TimerArming.duration);
    await elapse(tester, const Duration(minutes: 25));
    await tester.pumpUntilCubeRests();
  }

  final question = find.text('Done with Write report?');

  testWidgets('asks about the current task with Keep going and Done', (
    tester,
  ) async {
    await plan(['Write report', 'Email Sam']);

    await finishFocus(tester);

    expect(question, findsOneWidget);
    expect(find.text('Keep going'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('Done moves the next task onto the next focus face', (
    tester,
  ) async {
    await plan(['Write report', 'Email Sam']);
    await finishFocus(tester);

    await tester.tap(find.text('Done'));
    await tester.pumpUntilCubeRests();
    expect(question, findsNothing);
    expectFrontFace('5');

    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);

    expect(find.text('Email Sam'), findsOneWidget);
    expect(find.text('session 1 of 2'), findsOneWidget);
  });

  testWidgets('Keep going keeps the task on the next focus face', (
    tester,
  ) async {
    await plan(['Write report', 'Email Sam']);
    await finishFocus(tester);

    await tester.tap(find.text('Keep going'));
    await tester.pumpUntilCubeRests();
    expect(question, findsNothing);

    await goTo(tester, FaceSlot.third);
    await elapse(tester, TimerArming.duration);

    expect(find.text('Write report'), findsOneWidget);
    expect(find.text('session 2 of 2'), findsOneWidget);
  });

  testWidgets('goes away after 10 seconds with no answer', (tester) async {
    await plan(['Write report']);
    await finishFocus(tester);

    await elapse(tester, CheckIn.timeout);
    await tester.pumpUntilCubeRests();

    expect(question, findsNothing);
    expectFrontFace('5');
  });

  testWidgets('is not shown with no plan', (tester) async {
    await finishFocus(tester);

    expect(find.text('Keep going'), findsNothing);
    expect(find.text('Done'), findsNothing);
  });

  group('after a break', () {
    /// Runs a focus session, answers Keep going, and runs the 5-minute
    /// break the cube rolls to, to its end.
    Future<void> finishBreak(WidgetTester tester) async {
      await finishFocus(tester);
      await tester.tap(find.text('Keep going'));
      await tester.pumpUntilCubeRests();
      expectFrontFace('5');
      await elapse(tester, TimerArming.duration);
      await elapse(tester, const Duration(minutes: 5));
      await tester.pumpUntilCubeRests();
    }

    final backQuestion = find.text('Back to Write report?');

    testWidgets('asks to go back to the task with Continue and Switch task', (
      tester,
    ) async {
      await plan(['Write report', 'Email Sam']);

      await finishBreak(tester);

      expect(backQuestion, findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Switch task'), findsOneWidget);
    });

    testWidgets('Switch task moves the next task onto the next focus face', (
      tester,
    ) async {
      await plan(['Write report', 'Email Sam']);
      await finishBreak(tester);

      await tester.tap(find.text('Switch task'));
      await tester.pumpUntilCubeRests();
      expect(backQuestion, findsNothing);

      await goTo(tester, FaceSlot.third);
      await elapse(tester, TimerArming.duration);

      expect(find.text('Email Sam'), findsOneWidget);
      expect(find.text('session 1 of 2'), findsOneWidget);
    });

    testWidgets('Continue keeps the task on the next focus face', (
      tester,
    ) async {
      await plan(['Write report', 'Email Sam']);
      await finishBreak(tester);

      await tester.tap(find.text('Continue'));
      await tester.pumpUntilCubeRests();
      expect(backQuestion, findsNothing);

      await goTo(tester, FaceSlot.third);
      await elapse(tester, TimerArming.duration);

      expect(find.text('Write report'), findsOneWidget);
    });
  });

  group('for a screen reader', () {
    late SemanticsHandle semantics;
    setUp(
      () => semantics = TestWidgetsFlutterBinding.instance.ensureSemantics(),
    );
    tearDown(() => semantics.dispose());

    testWidgets('reads the question out as it appears', (tester) async {
      await plan(['Write report']);
      await finishFocus(tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Done with Write report?')),
        isSemantics(label: 'Done with Write report?', isLiveRegion: true),
      );
    });

    testWidgets('Done is a button it can press', (tester) async {
      await plan(['Write report', 'Email Sam']);
      await finishFocus(tester);

      tester.semantics.tap(find.semantics.byLabel('Done'));
      await tester.pumpUntilCubeRests();

      expect(question, findsNothing);
      expect(viewModelOf(tester).currentTask?.title, 'Email Sam');
    });

    testWidgets('Keep going is a button it can press', (tester) async {
      await plan(['Write report', 'Email Sam']);
      await finishFocus(tester);

      tester.semantics.tap(find.semantics.byLabel('Keep going'));
      await tester.pumpUntilCubeRests();

      expect(question, findsNothing);
      expect(viewModelOf(tester).currentTask?.title, 'Write report');
    });
  });

  /// Where the question is drawn as soon as the card appears, and once its
  /// entrance is over.
  Future<(Offset, Offset)> entrance(WidgetTester tester) async {
    await plan(['Write report']);
    await tester.pumpApp(clock: clock, prefs: prefs);
    await swipe(tester, const Offset(0, -120));
    await elapse(tester, TimerArming.duration);
    clock.advance(const Duration(minutes: 25));
    for (var frame = 0; frame < 100 && question.evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    final first = tester.getTopLeft(question);
    await tester.pump(const Duration(seconds: 1));
    return (first, tester.getTopLeft(question));
  }

  testWidgets('rises into place', (tester) async {
    final (first, last) = await entrance(tester);

    expect(first, isNot(last));
  });

  testWidgets('with Reduce Motion on, appears without moving', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);

    final (first, last) = await entrance(tester);

    expect(first, last);
  });
}
