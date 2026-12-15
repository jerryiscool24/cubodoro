import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';

/// The apps Focus lock lets through (#64), where the platform blocks app by
/// app: explained and picked as it goes on, then changed in Settings.
void main() {
  late FakeAllowListFocusLock lock;

  setUp(() => lock = FakeAllowListFocusLock());

  final toggle = find.widgetWithText(SwitchListTile, 'Focus lock');
  final turnOn = find.text('Turn on Focus lock');
  final allowedApps = find.widgetWithText(ListTile, 'Allowed apps');

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester, [FakeFocusLock? other]) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: memoryPrefs(),
      focusLock: other ?? lock,
    );
    await tester.longPress(find.byType(CubeView));
    await tester.pumpAndSettle();
  }

  testWidgets('the explanation says Phone and Messages may be blocked and '
      'asks to add them, before anything is asked', (tester) async {
    await openSettings(tester);
    expect(allowedApps, findsNothing);

    await tap(tester, toggle);

    expect(find.textContaining('can block Phone and Messages'), findsOneWidget);
    expect(lock.permissionRequests, 0);
    expect(lock.pickerStarts, isEmpty);
  });

  testWidgets('turning it on picks the apps, which Settings then counts and '
      'can change', (tester) async {
    await openSettings(tester);
    await tap(tester, toggle);
    await tap(tester, turnOn);

    expect(turnOn, findsNothing);
    expect(find.textContaining('3 apps stay open'), findsOneWidget);
    expect(find.textContaining('Add Phone, Messages'), findsOneWidget);

    lock.picks = const AllowList(selection: 'none', count: 0);
    await tap(tester, allowedApps);
    expect(find.textContaining('No apps stay open'), findsOneWidget);
  });

  testWidgets('cancelling the pick stays on the explanation with Focus lock '
      'off', (tester) async {
    lock.picks = null;
    await openSettings(tester);
    await tap(tester, toggle);
    await tap(tester, turnOn);

    expect(turnOn, findsOneWidget);
    await tap(tester, find.byTooltip('Close'));
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
  });

  testWidgets('too many apps are said so on the explanation, gone when it '
      'opens again', (tester) async {
    lock.picks = const AllowList(selection: 'many', count: 51);
    await openSettings(tester);
    await tap(tester, toggle);
    await tap(tester, turnOn);

    expect(find.textContaining('more than 50 apps'), findsOneWidget);

    await tap(tester, find.byTooltip('Close'));
    await tap(tester, toggle);
    expect(find.textContaining('more than 50 apps'), findsNothing);
  });

  testWidgets('a change that fails is said so in Settings', (tester) async {
    await openSettings(tester);
    await tap(tester, toggle);
    await tap(tester, turnOn);

    lock.picks = const AllowList(selection: 'many', count: 51);
    await tap(tester, allowedApps);
    expect(find.textContaining('more than 50 apps'), findsOneWidget);
    expect(find.textContaining('3 apps stay open'), findsOneWidget);

    lock.pickerFails = true;
    await tap(tester, allowedApps);
    expect(find.textContaining("didn't open"), findsOneWidget);
  });

  testWidgets('a platform that blocks no single apps has no allow '
      'list', (tester) async {
    await openSettings(tester, FakeFocusLock());
    await tap(tester, toggle);
    expect(find.textContaining('Phone and Messages'), findsNothing);

    await tap(tester, turnOn);
    expect(allowedApps, findsNothing);
  });

  testWidgets('the explanation and the row meet the tap target and label '
      'guidelines, at large text too', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    final handle = tester.ensureSemantics();
    await openSettings(tester);
    await tap(tester, toggle);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

    await tap(tester, turnOn);
    await tester.ensureVisible(allowedApps);
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
