import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/face_editor/widgets/face_editor.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

/// Editing a face from the cube (#21): a long-press flips a duration face
/// over to its editor, and saving flips back to the edited face.
void main() {
  /// Longer than the 350 ms flip to or from the editor.
  const flipTime = Duration(milliseconds: 400);

  /// Swipes from the Clock face to the 5-minute face and long-presses it.
  Future<void> openEditorOnFive(WidgetTester tester) async {
    await swipe(tester, const Offset(-120, 0));
    await tester.longPress(find.byType(CubeView));
    await tester.pump(flipTime);
  }

  testWidgets('a long-press on a duration face flips it to its editor', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await openEditorOnFive(tester);

    expect(find.byType(FaceEditor), findsOneWidget);
  });

  testWidgets('a long-press on the Clock face does not open an editor', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await tester.longPress(find.byType(CubeView));
    await tester.pump(flipTime);

    expect(find.byType(FaceEditor), findsNothing);
    expectFrontFace(clockLabel);
  });

  testWidgets('saving flips back to the edited face, kept after restart', (
    tester,
  ) async {
    final prefs = memoryPrefs();
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);
    await openEditorOnFive(tester);

    await tester.tap(find.byTooltip('Longer'));
    await tester.tap(find.byTooltip('Longer'));
    await tester.enterText(find.byType(EditableText), 'Stretch');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(flipTime);

    expect(find.byType(FaceEditor), findsNothing);
    expect(find.text('Stretch'), findsOneWidget);
    expect(digitsOn(tester, 'Stretch'), '07:00');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpApp(clock: FakeClock(testNow), prefs: prefs);
    await swipe(tester, const Offset(-120, 0));
    expect(digitsOn(tester, 'Stretch'), '07:00');
  });

  testWidgets('cancelling flips back to the face unchanged', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    await openEditorOnFive(tester);

    await tester.enterText(find.byType(EditableText), 'Stretch');
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(flipTime);

    expect(find.byType(FaceEditor), findsNothing);
    expect(find.text('Stretch'), findsNothing);
    expect(digitsOn(tester, '5'), '05:00');
  });

  testWidgets('with Reduce Motion on, the editor fades in and out in 250 ms '
      'without turning', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpApp(clock: FakeClock(testNow));
    await swipe(tester, const Offset(-120, 0));
    final editor = find.byType(FaceEditor);
    bool straightOn() =>
        tester.getRect(editor).width == tester.getSize(editor).width;
    double opacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(of: editor, matching: find.byType(FadeTransition))
              .first,
        )
        .opacity
        .value;

    await tester.longPress(find.byType(CubeView));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(straightOn(), isTrue, reason: 'never turns');
    expect(opacity(), inExclusiveRange(0, 1), reason: 'fading in');

    await tester.pump(const Duration(milliseconds: 130));
    expect(straightOn(), isTrue);
    expect(opacity(), 1);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(straightOn(), isTrue, reason: 'never turns');
    expect(opacity(), inExclusiveRange(0, 1), reason: 'fading out');

    await tester.pump(const Duration(milliseconds: 130));
    expect(editor, findsNothing);
    expectFrontFace('5');
  });

  testWidgets(
    'every editor control meets the tap target and label guidelines',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpApp(clock: FakeClock(testNow));
      await openEditorOnFive(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    },
  );

  testWidgets('the editor text scales with the system text size', (
    tester,
  ) async {
    Future<double> saveHeight(double scale) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpApp(clock: FakeClock(testNow));
      await openEditorOnFive(tester);
      return tester.getSize(find.text('Save')).height;
    }

    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final normal = await saveHeight(1);
    final large = await saveHeight(2);

    expect(large, greaterThan(normal * 1.5));
  });
}
