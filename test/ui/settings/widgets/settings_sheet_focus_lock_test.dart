import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/settings/widgets/focus_lock_explanation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';

/// The settings sheet's Focus lock section (#62): a toggle that explains
/// Focus lock before it asks for the permission.
void main() {
  late FakeFocusLock lock;
  late MockSharedPreferencesAsync prefs;

  setUp(() {
    lock = FakeFocusLock();
    prefs = memoryPrefs();
  });

  /// Boots the app (again, as after a restart) and opens its settings.
  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs,
      focusLock: lock,
    );
    await tester.longPress(find.byType(CubeView));
    await tester.pumpAndSettle();
  }

  final toggle = find.widgetWithText(SwitchListTile, 'Focus lock');
  final turnOn = find.text('Turn on Focus lock');

  bool isOn(WidgetTester tester) => tester.widget<SwitchListTile>(toggle).value;

  /// Taps [target], scrolled into view.
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('is hidden when the device cannot lock', (tester) async {
    lock.supported = false;

    await openSettings(tester);

    expect(find.text('Auto cycle'), findsOneWidget);
    expect(find.text('Focus lock'), findsNothing);
  });

  testWidgets('is off by default', (tester) async {
    await openSettings(tester);

    expect(isOn(tester), isFalse);
  });

  testWidgets('explains itself before asking permission, then is on and '
      'stays on', (tester) async {
    await openSettings(tester);

    await tap(tester, toggle);
    expect(find.textContaining('Other apps are blocked'), findsOneWidget);
    expect(find.textContaining('3 seconds'), findsOneWidget);
    expect(lock.permissionRequests, 0);

    await tap(tester, turnOn);
    expect(lock.permissionRequests, 1);
    expect(turnOn, findsNothing);
    expect(isOn(tester), isTrue);

    await openSettings(tester);
    expect(isOn(tester), isTrue);
  });

  for (final still in [true, false]) {
    testWidgets('the explanation ${still ? 'appears at once' : 'moves in'} '
        'with Reduce Motion ${still ? 'on' : 'off'}', (tester) async {
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      await openSettings(tester);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();

      await tester.tap(toggle);
      await tester.pump();
      await tester.pump();

      final route = ModalRoute.of(
        tester.element(find.byType(FocusLockExplanation)),
      );
      expect(route?.animation?.value, still ? 1 : lessThan(1));
      await tester.pumpAndSettle();
      expect(turnOn, findsOneWidget);
    });
  }

  testWidgets('closing the explanation asks nothing and leaves it off', (
    tester,
  ) async {
    await openSettings(tester);
    await tap(tester, toggle);

    await tap(tester, find.byTooltip('Close'));

    expect(lock.permissionRequests, 0);
    expect(isOn(tester), isFalse);
  });

  testWidgets('a refusal says so and leaves it off', (tester) async {
    lock.grants = false;
    await openSettings(tester);
    await tap(tester, toggle);

    await tap(tester, turnOn);
    expect(find.textContaining('Focus lock is still off'), findsOneWidget);

    await tap(tester, find.byTooltip('Close'));
    expect(isOn(tester), isFalse);

    await tap(tester, toggle);
    expect(find.textContaining('Focus lock is still off'), findsNothing);
  });

  testWidgets('turning it off asks nothing', (tester) async {
    await SettingsRepository(database: deviceDatabase(prefs))
        .saveFocusLock(true);
    await openSettings(tester);
    expect(isOn(tester), isTrue);

    await tap(tester, toggle);

    expect(isOn(tester), isFalse);
    expect(turnOn, findsNothing);
  });

  testWidgets('a revoked permission turns it off', (tester) async {
    await SettingsRepository(database: deviceDatabase(prefs))
        .saveFocusLock(true);
    await openSettings(tester);

    lock.report(FocusLockEvent.permissionRevoked);
    await tester.pumpAndSettle();

    expect(isOn(tester), isFalse);
  });

  testWidgets('the explanation meets the tap target and label guidelines, '
      'at large text too', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    final handle = tester.ensureSemantics();
    await openSettings(tester);
    await tap(tester, toggle);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
