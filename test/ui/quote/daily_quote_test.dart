import 'dart:io';

import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/models/quote.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:cubodoro/ui/quote/widgets/quote_view.dart';
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/helpers.dart';

/// The daily quote (#53): the first launch of each local day opens on a
/// quote, before Today's intention, unless it is turned off in Settings.
void main() {
  final bundled = Quote.listFromJson(
    File('assets/quotes/quotes.json').readAsStringSync(),
  );

  /// Launches the app (again, if it ran before) over [prefs] at [clock]'s
  /// time, through the launch gate.
  Future<void> launch(
    WidgetTester tester,
    FakeClock clock,
    MockSharedPreferencesAsync prefs, {
    FakeFileShareService? fileShare,
  }) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpApp(
      clock: clock,
      prefs: prefs,
      fileShare: fileShare,
      openOnCube: false,
    );
  }

  bool isShown(Quote quote) => find.text(quote.text).evaluate().isNotEmpty;

  /// The bundled quote on screen now.
  Quote shownQuote() => bundled.singleWhere(isShown);

  /// Whether any bundled quote is on screen.
  bool quoteShown() => bundled.any(isShown);

  /// Moves past the quote and the intention to the cube.
  Future<void> goToCube(WidgetTester tester) async {
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
  }

  testWidgets('the first launch opens on a bundled quote and its author', (
    tester,
  ) async {
    await launch(tester, FakeClock(testNow), memoryPrefs());

    expect(find.byType(QuoteView), findsOneWidget);
    expect(find.byType(IntentionView), findsNothing);
    expect(find.textContaining(shownQuote().author), findsOneWidget);
  });

  testWidgets("with no quote to show, the app goes on to Today's intention", (
    tester,
  ) async {
    final prefs = memoryPrefs();
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs,
      database: _QuotelessDatabase(),
      openOnCube: false,
    );

    expect(find.byType(QuoteView), findsNothing);
    expect(find.byType(IntentionView), findsOneWidget);
  });

  testWidgets("Continue goes on to Today's intention", (tester) async {
    await launch(tester, FakeClock(testNow), memoryPrefs());

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.byType(QuoteView), findsNothing);
    expect(find.byType(IntentionView), findsOneWidget);
  });

  testWidgets('a tap anywhere dismisses the quote', (tester) async {
    await launch(tester, FakeClock(testNow), memoryPrefs());

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    expect(find.byType(QuoteView), findsNothing);
    expect(find.byType(IntentionView), findsOneWidget);
  });

  testWidgets('a relaunch the same day goes straight to the cube', (
    tester,
  ) async {
    final clock = FakeClock(testNow);
    final prefs = memoryPrefs();
    await launch(tester, clock, prefs);
    await goToCube(tester);

    clock.setTo(DateTime(2026, 12, 12, 23, 59));
    await launch(tester, clock, prefs);

    expect(find.byType(QuoteView), findsNothing);
    expect(find.byType(CubeView), findsOneWidget);
  });

  testWidgets('a relaunch on the quote itself does not show it again', (
    tester,
  ) async {
    final clock = FakeClock(testNow);
    final prefs = memoryPrefs();
    await launch(tester, clock, prefs);

    await launch(tester, clock, prefs);

    expect(find.byType(QuoteView), findsNothing);
    expect(find.byType(IntentionView), findsOneWidget);
  });

  testWidgets('the next local day shows another quote', (tester) async {
    final clock = FakeClock(DateTime(2026, 12, 12, 23, 59));
    final prefs = memoryPrefs();
    await launch(tester, clock, prefs);
    final first = shownQuote();
    await goToCube(tester);

    clock.setTo(DateTime(2026, 12, 13, 0, 1));
    await launch(tester, clock, prefs);

    expect(find.byType(QuoteView), findsOneWidget);
    expect(shownQuote(), isNot(first));
  });

  testWidgets('a long-press shares the quote and its author', (tester) async {
    final fileShare = FakeFileShareService();
    await launch(
      tester,
      FakeClock(testNow),
      memoryPrefs(),
      fileShare: fileShare,
    );
    final quote = shownQuote();

    await tester.longPress(find.text(quote.text));
    await tester.pumpAndSettle();

    final shared = fileShare.sharedTexts.single;
    expect(shared, contains(quote.text));
    expect(shared, contains(quote.author));
    expect(find.byType(QuoteView), findsOneWidget);
  });

  testWidgets('a share sheet that fails to open says so', (tester) async {
    final fileShare = FakeFileShareService()
      ..shareError = Exception('No share sheet');
    await launch(
      tester,
      FakeClock(testNow),
      memoryPrefs(),
      fileShare: fileShare,
    );

    await tester.longPress(find.text(shownQuote().text));
    await tester.pumpAndSettle();

    // Every scaffold shows the snack bar, the blurred cube's too.
    expect(find.text("Couldn't open the share sheet."), findsWidgets);
    expect(find.byType(QuoteView), findsOneWidget);
  });

  testWidgets('a screen reader reads the quote and its author', (tester) async {
    final semantics = tester.ensureSemantics();
    await launch(tester, FakeClock(testNow), memoryPrefs());
    final quote = shownQuote();

    final card = tester.getSemantics(
      find.bySemanticsLabel(RegExp(RegExp.escape(quote.text))),
    );
    expect(card.label, contains(quote.author));
    expect(
      card.getSemanticsData().hasAction(SemanticsAction.longPress),
      isTrue,
    );
    semantics.dispose();
  });

  group('the Settings toggle', () {
    Future<void> openSettings(WidgetTester tester) async {
      await tester.longPress(find.byType(CubeView));
      await tester.pumpAndSettle();
    }

    testWidgets('is on by default', (tester) async {
      await tester.pumpApp(clock: FakeClock(testNow), prefs: memoryPrefs());
      await openSettings(tester);

      expect(find.text('Daily quote'), findsOneWidget);
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Daily quote'),
            )
            .value,
        isTrue,
      );
    });

    testWidgets("turned off, the next day opens on Today's intention", (
      tester,
    ) async {
      final clock = FakeClock(testNow);
      final prefs = memoryPrefs();
      await launch(tester, clock, prefs);
      await goToCube(tester);
      await openSettings(tester);

      await tester.tap(find.text('Daily quote'));
      await tester.pumpAndSettle();

      clock.setTo(DateTime(2026, 12, 13, 9));
      await launch(tester, clock, prefs);

      expect(find.byType(QuoteView), findsNothing);
      expect(find.byType(IntentionView), findsOneWidget);
    });
  });

  group('Reduce Motion', () {
    void reduceMotion(WidgetTester tester, {required bool on}) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: on);
    }

    tearDown(
      () => TestWidgetsFlutterBinding.instance.platformDispatcher
          .clearAccessibilityFeaturesTestValue(),
    );

    /// Where the quote's words are drawn as soon as they appear, and once
    /// the card's entrance is over, on the first launch of a day.
    Future<(Offset, Offset)> entrance(WidgetTester tester) async {
      final clock = FakeClock(testNow);
      final prefs = memoryPrefs();
      await tester.pumpWidget(
        CubodoroApp(
          providers: buildProviders(
            clock: clock,
            haptics: FakeHaptics(),
            prefs: prefs,
            database: deviceDatabase(prefs),
            notifications: FakeNotifications(),
            alerts: FakeAlerts(),
            fileShare: FakeFileShareService(),
          ),
        ),
      );
      for (var frame = 0; frame < 100 && !quoteShown(); frame++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      final words = find.text(shownQuote().text);
      final first = tester.getTopLeft(words);
      await tester.pumpAndSettle();
      return (first, tester.getTopLeft(words));
    }

    testWidgets('the card rises into place', (tester) async {
      final (first, last) = await entrance(tester);

      expect(first, isNot(last));
    });

    testWidgets('with Reduce Motion on, the card only fades in', (
      tester,
    ) async {
      reduceMotion(tester, on: true);

      final (first, last) = await entrance(tester);

      expect(first, last);
    });
  });
}

/// A database that cannot store the quote order, so there is no quote
/// today.
class _QuotelessDatabase extends DatabaseService {
  new() : super(NativeDatabase.memory());

  @override
  Future<void> putSetting(String key, String value) {
    if (key == SettingsRepository.quoteSeedKey) {
      throw Exception('Cannot store $key');
    }
    return super.putSetting(key, value);
  }
}
