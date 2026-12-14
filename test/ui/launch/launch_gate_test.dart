import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:cubodoro/ui/quote/widgets/quote_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/helpers.dart';

/// The launch gate (#49): the daily quote, then Today's intention, open the
/// first launch of each local day; any other launch opens on the cube.
void main() {
  /// Launches the app (again, if it ran before) over [prefs] at [clock]'s
  /// time, through the launch gate.
  Future<void> launch(
    WidgetTester tester,
    FakeClock clock,
    MockSharedPreferencesAsync prefs,
  ) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpApp(clock: clock, prefs: prefs, openOnCube: false);
  }

  /// Moves past the daily quote (#53), shown before the intention.
  Future<void> passQuote(WidgetTester tester) async {
    expect(find.byType(QuoteView), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
  }

  testWidgets("the first launch opens on the quote, then Today's intention", (
    tester,
  ) async {
    await launch(tester, FakeClock(testNow), memoryPrefs());
    await passQuote(tester);

    expect(find.byType(IntentionView), findsOneWidget);
    expect(find.byType(CubeView), findsNothing);
  });

  testWidgets('Skip goes on to the cube', (tester) async {
    await launch(tester, FakeClock(testNow), memoryPrefs());
    await passQuote(tester);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.byType(IntentionView), findsNothing);
    expect(find.byType(CubeView), findsOneWidget);
  });

  testWidgets('a relaunch the same day opens on the cube', (tester) async {
    final clock = FakeClock(testNow);
    final prefs = memoryPrefs();
    await launch(tester, clock, prefs);
    await passQuote(tester);

    clock.setTo(DateTime(2026, 12, 12, 23, 59));
    await launch(tester, clock, prefs);

    expect(find.byType(IntentionView), findsNothing);
    expect(find.byType(CubeView), findsOneWidget);
  });

  testWidgets('a launch the next local day shows the intention again', (
    tester,
  ) async {
    final clock = FakeClock(DateTime(2026, 12, 12, 23, 59));
    final prefs = memoryPrefs();
    await launch(tester, clock, prefs);
    await passQuote(tester);
    await launch(tester, clock, prefs);
    expect(find.byType(CubeView), findsOneWidget);

    clock.setTo(DateTime(2026, 12, 13, 0, 1));
    await launch(tester, clock, prefs);
    await passQuote(tester);

    expect(find.byType(IntentionView), findsOneWidget);
  });

  testWidgets('pumpApp opens on the cube unless asked for the gate', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow));

    expect(find.byType(CubeView), findsOneWidget);
  });
}
