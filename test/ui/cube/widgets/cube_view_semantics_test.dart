import 'dart:convert';

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

void main() {
  late SemanticsHandle semantics;
  setUp(() => semantics = TestWidgetsFlutterBinding.instance.ensureSemantics());
  tearDown(() => semantics.dispose());

  /// The cube's one screen-reader node: the front face's label and the
  /// cube's actions.
  SemanticsFinder cube() => find.semantics.byPredicate(
    (node) =>
        node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ?? false,
  );

  SemanticsNode cubeNode(WidgetTester tester) => cube().evaluate().single;

  /// The labels of the custom actions the cube offers now (leaving out the
  /// hints that override what a double-tap or long-press is called).
  Set<String> actionsOffered(WidgetTester tester) {
    final ids = cubeNode(tester).getSemanticsData().customSemanticsActionIds!;
    return {for (final id in ids) ?CustomSemanticsAction.getAction(id)!.label};
  }

  /// Performs the cube's custom action labelled [label].
  Future<void> act(WidgetTester tester, String label) async {
    tester.semantics.customAction(cube(), CustomSemanticsAction(label: label));
    await tester.pumpUntilCubeRests();
  }

  /// The label of the face in front.
  String frontFace() => allFaceLabels.singleWhere(
    (label) => find.text(label).evaluate().isNotEmpty,
  );

  testWidgets("the Clock face reads out its name and today's rounds", (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    expect(cubeNode(tester).label, 'Clock, 0 of 8 focus rounds today');
  });

  for (final (direction, swipeBy) in const [
    ('up', Offset(0, -120)),
    ('down', Offset(0, 120)),
    ('left', Offset(-120, 0)),
    ('right', Offset(120, 0)),
  ]) {
    testWidgets('"Flip $direction" lands where a swipe $direction does', (
      tester,
    ) async {
      await tester.pumpApp(clock: FakeClock(testNow));
      await swipe(tester, swipeBy);
      final swiped = frontFace();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpApp(clock: FakeClock(testNow));
      expectFrontFace(clockLabel);
      await act(tester, 'Flip $direction');

      expectFrontFace(swiped);
    });
  }

  group('a duration face', () {
    late FakeClock clock;

    /// Lands on the 5-minute break face, arming it.
    Future<void> landOnFiveMinutes(WidgetTester tester) async {
      clock = FakeClock(testNow);
      await tester.pumpApp(clock: clock);
      await act(tester, 'Flip left');
      expectFrontFace('5');
    }

    /// Moves the clock on by [duration] and draws a frame.
    Future<void> elapse(WidgetTester tester, Duration duration) async {
      clock.advance(duration);
      await tester.pump(const Duration(milliseconds: 16));
    }

    testWidgets('reads out its kind and length while it arms', (tester) async {
      await landOnFiveMinutes(tester);

      expect(cubeNode(tester).label, '5 minute break, starting');
    });

    testWidgets('reads out the time left while it runs', (tester) async {
      await landOnFiveMinutes(tester);
      await elapse(tester, const Duration(milliseconds: 1500));
      expect(cubeNode(tester).label, '5 minute break, 5 minutes left');

      await elapse(tester, const Duration(seconds: 47));
      expect(
        cubeNode(tester).label,
        '5 minute break, 4 minutes 13 seconds left',
      );

      await elapse(tester, const Duration(minutes: 3, seconds: 12));
      expect(cubeNode(tester).label, '5 minute break, 1 minute 1 second left');

      await elapse(tester, const Duration(seconds: 2));
      expect(cubeNode(tester).label, '5 minute break, 59 seconds left');
    });

    testWidgets('pauses and resumes from the actions or a double-tap', (
      tester,
    ) async {
      await landOnFiveMinutes(tester);
      await elapse(tester, const Duration(milliseconds: 2500));

      await act(tester, 'Pause timer');
      expect(find.text('paused'), findsOneWidget);
      expect(
        cubeNode(tester).label,
        '5 minute break, paused, 4 minutes 59 seconds left',
      );

      await act(tester, 'Resume timer');
      expect(find.text('paused'), findsNothing);

      tester.semantics.tap(cube());
      await tester.pump();
      expect(find.text('paused'), findsOneWidget);

      tester.semantics.tap(cube());
      await tester.pump();
      expect(find.text('paused'), findsNothing);
    });

    testWidgets('says when its session has finished', (tester) async {
      await landOnFiveMinutes(tester);
      await elapse(tester, const Duration(minutes: 5, seconds: 2));

      expect(cubeNode(tester).label, '5 minute break, finished');
    });
  });

  testWidgets('a focus face reads out its own label, kind and length', (
    tester,
  ) async {
    final faces = [
      for (final face in Face.defaults)
        if (face.minutes == 25) face.copyWith(label: 'Deep work') else face,
    ];
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: memoryPrefs({
        FacesRepository.storageKey: jsonEncode([
          for (final face in faces)
            {
              'slot': face.slot.name,
              'minutes': face.minutes,
              'label': face.label,
              'ringColor': face.ringColor,
              'kind': face.kind.name,
            },
        ]),
      }),
    );

    await act(tester, 'Flip up');

    expect(cubeNode(tester).label, 'Deep work, 25 minute focus, starting');
  });

  testWidgets('offers "Open settings" on the Clock face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    expect(actionsOffered(tester), isNot(contains('Edit face')));

    await act(tester, 'Open settings');
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('offers "Edit face" on an idle duration face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    await act(tester, 'Flip left');
    expect(actionsOffered(tester), isNot(contains('Open settings')));

    await act(tester, 'Edit face');
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('offers only flips and pause while a session runs', (
    tester,
  ) async {
    final clock = FakeClock(testNow);
    await tester.pumpApp(clock: clock);
    await act(tester, 'Flip left');
    clock.advance(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 16));

    expect(actionsOffered(tester), {
      'Flip up',
      'Flip down',
      'Flip left',
      'Flip right',
      'Pause timer',
    });
  });

  for (final (name, landOn) in [
    ('the Clock face', <String>[]),
    ('a running face', ['Flip left']),
  ]) {
    testWidgets('$name meets the tap target and labelling guidelines', (
      tester,
    ) async {
      final clock = FakeClock(testNow);
      await tester.pumpApp(clock: clock);
      for (final action in landOn) {
        await act(tester, action);
      }
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 16));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
  }
}
