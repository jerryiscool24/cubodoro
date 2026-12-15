import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/recap/widgets/recap_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The day recap (#58), opened from the Recap button on the Clock face:
/// tasks done of planned, Pomodoros completed and focus minutes for today,
/// each read with its label by a screen reader.
void main() {
  late FakeClock clock;
  late MockSharedPreferencesAsync prefs;

  setUp(() {
    clock = FakeClock(testNow);
    prefs = memoryPrefs();
  });

  /// Logs a focus session planned for [minutes] that ended [ago] before
  /// now, ending with [outcome].
  Future<void> logFocus({
    required int minutes,
    Duration ago = const Duration(hours: 1),
    SessionOutcome outcome = SessionOutcome.completed,
  }) {
    final endedAt = clock.now().subtract(ago);
    return SessionRepository(
      database: deviceDatabase(prefs),
      clock: clock,
    ).record(
      SessionRecord(
        slot: FaceSlot.third,
        kind: FaceKind.focus,
        startedAt: endedAt.subtract(Duration(minutes: minutes)),
        endedAt: endedAt,
        planned: Duration(minutes: minutes),
        outcome: outcome,
      ),
    );
  }

  /// Plans [titles] for today, marking the first [done] of them done.
  Future<void> plan(List<String> titles, {int done = 0}) async {
    final tasks = TaskRepository(database: deviceDatabase(prefs), clock: clock);
    for (final title in titles) {
      await tasks.addTask(testNow, title: title);
    }
    final plan = await deviceDatabase(prefs).tasks.on('2026-12-12');
    for (final task in plan.take(done)) {
      await tasks.saveTask(task.copyWith(status: TaskStatus.done));
    }
  }

  Finder recapButton() => find.bySemanticsLabel("Today's recap");

  Future<void> openRecap(WidgetTester tester) async {
    await tester.pumpApp(clock: clock, prefs: prefs);
    await tester.tap(recapButton());
    await tester.pumpAndSettle();
  }

  testWidgets("the Recap button opens today's figures, read with their "
      'labels', (tester) async {
    final semantics = tester.ensureSemantics();
    await plan(['Write report', 'Email Sam', 'Review'], done: 2);
    await logFocus(minutes: 25);
    await logFocus(minutes: 45);
    await logFocus(minutes: 25, outcome: SessionOutcome.stopped);

    await openRecap(tester);

    expect(find.byType(RecapView), findsOneWidget);
    expect(find.bySemanticsLabel('2 of 3 tasks done'), findsOneWidget);
    expect(find.bySemanticsLabel('2 Pomodoros completed'), findsOneWidget);
    expect(find.bySemanticsLabel('70 focus minutes'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('with no plan, shows Pomodoros and minutes but no tasks', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await logFocus(minutes: 25);

    await openRecap(tester);

    expect(find.bySemanticsLabel(RegExp('tasks done')), findsNothing);
    expect(find.bySemanticsLabel('1 Pomodoro completed'), findsOneWidget);
    expect(find.bySemanticsLabel('25 focus minutes'), findsOneWidget);
    semantics.dispose();
  });

  for (final (escapes, label) in [
    (1, '1 escape from Focus lock'),
    (2, '2 escapes from Focus lock'),
  ]) {
    testWidgets('shows $escapes of today as escapes', (tester) async {
      final semantics = tester.ensureSemantics();
      for (var i = 0; i < escapes; i++) {
        await logFocus(minutes: 25, outcome: SessionOutcome.interrupted);
      }

      await openRecap(tester);

      expect(find.bySemanticsLabel(label), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('says nothing of escapes on a day with none', (tester) async {
    final semantics = tester.ensureSemantics();
    await logFocus(minutes: 25);

    await openRecap(tester);

    expect(find.bySemanticsLabel(RegExp('escape')), findsNothing);
    semantics.dispose();
  });

  testWidgets('closing the recap returns to the cube', (tester) async {
    final semantics = tester.ensureSemantics();
    await openRecap(tester);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(RecapView), findsNothing);
    expect(find.byType(CubeView), findsOneWidget);
    semantics.dispose();
  });

  group('Reduce Motion', () {
    tearDown(
      () => TestWidgetsFlutterBinding.instance.platformDispatcher
          .clearAccessibilityFeaturesTestValue(),
    );

    /// How opaque the recap is on the first frame after the Recap button
    /// is tapped, with Reduce Motion [on] or off.
    Future<double> firstFrameOpacity(
      WidgetTester tester, {
      required bool on,
    }) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: on);
      await tester.pumpApp(clock: clock, prefs: prefs);
      await tester.tap(recapButton());
      await tester.pump();
      await tester.pump();
      final fade = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.byType(RecapView),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      final opacity = fade.opacity.value;
      await tester.pumpAndSettle();
      return opacity;
    }

    testWidgets('on, the recap appears at once, without fading in', (
      tester,
    ) async {
      expect(await firstFrameOpacity(tester, on: true), 1);
    });

    testWidgets('off, the recap fades in', (tester) async {
      expect(await firstFrameOpacity(tester, on: false), lessThan(1));
    });
  });
}
