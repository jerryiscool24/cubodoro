import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The label each face shows: the Clock face, then the default durations.
const _clock = 'Clock';
const List<String> _allLabels = [_clock, '5', '15', '25', '45', '60'];

void main() {
  Future<void> swipe(WidgetTester tester, Offset by) async {
    await tester.drag(find.byType(CubeView), by);
    await tester.pumpAndSettle();
  }

  /// Fails unless [label] is the only face label on screen.
  void expectFrontFace(String label) {
    for (final other in _allLabels) {
      expect(
        find.text(other),
        other == label ? findsOneWidget : findsNothing,
        reason: 'front face should be "$label"',
      );
    }
  }

  testWidgets('a fresh install shows the Clock face first', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    expectFrontFace(_clock);
  });

  testWidgets('swiping flips the cube to a new front face', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');

    await swipe(tester, const Offset(-120, 0));
    expectFrontFace('5');

    await swipe(tester, const Offset(0, 120));
    expectFrontFace(_clock);
  });

  testWidgets('a tiny drag does not flip the cube', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    await swipe(tester, const Offset(0, -6));

    expectFrontFace(_clock);
  });

  testWidgets('every landed face reads upright on screen', (tester) async {
    await tester.pumpApp(clock: FakeClock(testNow));
    const swipes = [
      Offset(0, -120),
      Offset(-120, 0),
      Offset(0, 120),
      Offset(120, 0),
      Offset(0, 120),
      Offset(-120, 0),
      Offset(0, -120),
      Offset(0, -120),
      Offset(120, 0),
    ];

    for (final (index, by) in swipes.indexed) {
      await swipe(tester, by);
      final label = _allLabels.singleWhere(
        (text) => find.text(text).evaluate().isNotEmpty,
      );
      // Upright text has its own top-left corner up and to the left of its
      // bottom-right corner on screen, whatever 3D transform placed it.
      final topLeft = tester.getTopLeft(find.text(label));
      final bottomRight = tester.getBottomRight(find.text(label));
      expect(
        topLeft.dx < bottomRight.dx && topLeft.dy < bottomRight.dy,
        isTrue,
        reason:
            'after swipe ${index + 1}, "$label" is not upright '
            '($topLeft to $bottomRight)',
      );
    }
  });
}
