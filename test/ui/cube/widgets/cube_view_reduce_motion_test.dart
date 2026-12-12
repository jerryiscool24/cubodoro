import 'dart:math' as math;

import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../helpers/helpers.dart';
import 'cube_view_finders.dart';

/// Reduce Motion (#24): the device's setting picks the cube's motion
/// profile, so every flip, including the auto-roll, is a plain eased turn.
void main() {
  CubeViewModel viewModelOf(WidgetTester tester) =>
      tester.element(find.byType(CubeView)).read<CubeViewModel>();

  void reduceMotion(WidgetTester tester, {required bool on}) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: on);
  }

  tearDown(
    () => TestWidgetsFlutterBinding.instance.platformDispatcher
        .clearAccessibilityFeaturesTestValue(),
  );

  testWidgets('the cube moves with the standard profile by default', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    expect(viewModelOf(tester).motion, same(CubeMotion.standard));
  });

  testWidgets('with Reduce Motion on, the cube uses the reduced profile', (
    tester,
  ) async {
    reduceMotion(tester, on: true);
    await tester.pumpApp(clock: FakeClock(testNow));

    expect(viewModelOf(tester).motion, same(CubeMotion.reduced));
  });

  testWidgets('follows the setting as it changes', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    reduceMotion(tester, on: true);
    await tester.pump();
    expect(viewModelOf(tester).motion, same(CubeMotion.reduced));

    reduceMotion(tester, on: false);
    await tester.pump();
    expect(viewModelOf(tester).motion, same(CubeMotion.standard));
  });

  testWidgets('with Reduce Motion on, a swipe lands in 250 ms without '
      'overshoot or squash', (tester) async {
    reduceMotion(tester, on: true);
    await tester.pumpApp(clock: FakeClock(testNow));
    final viewModel = viewModelOf(tester);
    var furthest = 0.0;
    final squashes = <({double x, double y})>{};
    viewModel.addListener(() {
      furthest = math.max(furthest, viewModel.dragProgress);
      squashes.add(viewModel.squashScale);
    });

    await tester.drag(find.byType(CubeView), const Offset(0, -120));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump();

    expect(viewModel.acceptsInput, isTrue);
    expectFrontFace('25');
    expect(furthest, lessThanOrEqualTo(1));
    expect(squashes, {(x: 1.0, y: 1.0)});
  });
}
