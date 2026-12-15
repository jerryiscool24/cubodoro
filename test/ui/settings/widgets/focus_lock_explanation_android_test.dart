import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';

/// What the Focus lock explanation adds on Android (#63), where the app is
/// pinned: what the user meets there and on no other platform.
void main() {
  /// What each of the points says, in part.
  final points = [
    find.textContaining('asks you to confirm each time'),
    find.textContaining('Calls and notifications are hidden'),
    find.textContaining('lock screen'),
    find.textContaining('marked interrupted'),
  ];

  Future<void> openExplanation(
    WidgetTester tester, {
    required bool pinsApp,
  }) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      focusLock: FakeFocusLock()..pinsApp = pinsApp,
    );
    await tester.longPress(find.byType(CubeView));
    await tester.pumpAndSettle();
    final toggle = find.widgetWithText(SwitchListTile, 'Focus lock');
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'tells of the prompt, hidden calls, the lock screen and unpinning',
    (tester) async {
      await openExplanation(tester, pinsApp: true);

      for (final point in points) {
        expect(point, findsOneWidget);
      }
      expect(find.textContaining('may ask you to allow this'), findsNothing);
    },
  );

  testWidgets('says none of it where other apps are blocked instead', (
    tester,
  ) async {
    await openExplanation(tester, pinsApp: false);

    expect(find.textContaining('Other apps are blocked'), findsOneWidget);
    for (final point in points) {
      expect(point, findsNothing);
    }
  });
}
