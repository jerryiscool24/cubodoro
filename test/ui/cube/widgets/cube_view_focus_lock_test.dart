import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

/// Focus lock on the cube screen (#62): leaving a locked focus session
/// shows how to end it, and a 3-second hold on the Clock face does.
void main() {
  late FakeClock clock;
  late FakeFocusLock lock;
  late MockSharedPreferencesAsync prefs;

  setUp(() {
    clock = FakeClock(testNow);
    lock = FakeFocusLock();
    prefs = memoryPrefs();
  });

  Future<void> elapse(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    await tester.pump(const Duration(milliseconds: 16));
  }

  TimerState timer(WidgetTester tester) =>
      tester.element(find.byType(CubeView)).read<CubeViewModel>().timer;

  /// Runs a locked 25-minute focus session.
  Future<void> startFocus(WidgetTester tester) async {
    await SettingsRepository(database: deviceDatabase(prefs))
        .saveFocusLock(true);
    await tester.pumpApp(clock: clock, prefs: prefs, focusLock: lock);
    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');
    await elapse(tester, TimerArming.duration);
    await tester.pump();
    expect(lock.lockedUntil, lock.lockFails ? isNull : isNotNull);
  }

  /// Runs a locked focus session, then flips to the Clock face.
  Future<void> leaveFocus(WidgetTester tester) async {
    await startFocus(tester);
    await swipe(tester, const Offset(0, 120));
    expectFrontFace(clockLabel);
  }

  final notLocked = find.text("This session isn't locked");
  final stillOn = find.text('Your focus session is still on');
  final paused = find.text('Your focus session is paused');

  testWidgets('nothing about ending shows on the session itself', (
    tester,
  ) async {
    await startFocus(tester);

    expect(stillOn, findsNothing);
    expect(paused, findsNothing);
    expect(notLocked, findsNothing);
  });

  testWidgets('a lock that failed is said and read out, and the session goes '
      'on', (tester) async {
    final semantics = tester.ensureSemantics();
    lock.lockFails = true;
    await startFocus(tester);

    expect(notLocked, findsOneWidget);
    expect(
      find.semantics.byPredicate((node) {
        final data = node.getSemanticsData();
        return data.flagsCollection.isLiveRegion &&
            data.label.startsWith("This session isn't locked");
      }),
      findsOne,
    );
    expect(timer(tester), isA<TimerRunning>());
    // The cube under it still takes a tap.
    await tester.tap(find.byType(CubeView));
    await tester.pump(const Duration(seconds: 1));
    expect(timer(tester), isA<TimerPaused>());
    expect(notLocked, findsNothing);
    semantics.dispose();
  });

  testWidgets('the Clock face says how to end it, with no Plan or Recap', (
    tester,
  ) async {
    await leaveFocus(tester);

    expect(paused, findsOneWidget);
    expect(
      find.text('Hold the cube for 3 seconds to end it, or flip back.'),
      findsOneWidget,
    );
    expect(find.text('Plan'), findsNothing);
    expect(find.text('Recap'), findsNothing);
  });

  testWidgets('a break face says it is paused and points to the Clock face', (
    tester,
  ) async {
    await startFocus(tester);
    await swipe(tester, const Offset(-120, 0));

    expect(stillOn, findsNothing);
    expect(paused, findsOneWidget);
    expect(
      find.text('Flip back to it, or to the Clock face to end it.'),
      findsOneWidget,
    );
  });

  testWidgets('a 3-second hold ends the session, filling a bar', (
    tester,
  ) async {
    await leaveFocus(tester);

    final finger = await tester.startGesture(
      tester.getCenter(find.text(clockLabel)),
    );
    await elapse(tester, const Duration(milliseconds: 1500));
    await tester.pump();
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.5);
    await elapse(tester, const Duration(milliseconds: 1500));
    await finger.up();
    await tester.pumpAndSettle();

    expect(timer(tester), const TimerIdle());
    expect(paused, findsNothing);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('a shorter hold neither ends it nor opens settings', (
    tester,
  ) async {
    await leaveFocus(tester);

    final finger = await tester.startGesture(
      tester.getCenter(find.text(clockLabel)),
    );
    await elapse(tester, const Duration(milliseconds: 2900));
    await tester.pump(const Duration(milliseconds: 600));
    await finger.up();
    await elapse(tester, const Duration(seconds: 2));

    expect(timer(tester), isA<TimerPaused>());
    expect(paused, findsOneWidget);
    expect(find.text('Auto cycle'), findsNothing);
  });

  testWidgets('Settings stays open to turn Focus lock off, which ends the '
      'session', (tester) async {
    await leaveFocus(tester);

    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final toggle = find.widgetWithText(SwitchListTile, 'Focus lock');
    await tester.ensureVisible(toggle);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(timer(tester), const TimerIdle());
    expect(lock.lockedUntil, isNull);
  });

  testWidgets('deleting all data from there unlocks, with nothing logged '
      'after it', (tester) async {
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await leaveFocus(tester);
    final cube = tester.element(find.byType(CubeView)).read<CubeViewModel>();
    await tap(find.text('Settings'));
    await tap(find.text('Delete all data'));
    await tap(find.text('Continue'));
    await tap(find.text('Delete'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    expect(cube.timer, const TimerIdle());
    expect(cube.lockedFocus.setting.isOn, isFalse);
    expect(lock.lockedUntil, isNull);
    final sessions = SessionRepository(
      database: deviceDatabase(prefs),
      clock: clock,
    );
    expect(await sessions.recordsRead(clock.now()), isEmpty);
  });

  testWidgets('a screen reader ends it with an action, and hears how', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await leaveFocus(tester);
    const action = CustomSemanticsAction(label: 'End focus session');
    final cube = find.semantics.byPredicate(
      (node) =>
          node.getSemanticsData().customSemanticsActionIds?.contains(
            CustomSemanticsAction.getIdentifier(action),
          ) ??
          false,
    );
    expect(cube, findsOne);
    expect(find.semantics.byFlag(SemanticsFlag.isLiveRegion), findsOne);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    tester.semantics.customAction(cube, action);
    await tester.pumpAndSettle();

    expect(timer(tester), const TimerIdle());
    expect(cube, findsNothing);
    semantics.dispose();
  });
}
