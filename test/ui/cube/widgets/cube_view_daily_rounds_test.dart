import 'package:cubodoro/data/repositories/daily_stats_repository.dart';
import 'package:cubodoro/ui/core/painters/daily_dots_painter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// Today's focus rounds on the Clock face of the cube screen (#20).
void main() {
  DailyDotsPainter dotsOnScreen(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.byWidgetPredicate(
                  (widget) =>
                      widget is CustomPaint &&
                      widget.painter is DailyDotsPainter,
                ),
              )
              .painter!
          as DailyDotsPainter;

  testWidgets('a fresh install shows no rounds against a goal of 8', (
    tester,
  ) async {
    await tester.pumpApp(clock: FakeClock(testNow), prefs: memoryPrefs());

    final dots = dotsOnScreen(tester);
    expect((dots.rounds, dots.goal), (0, 8));
    expect(
      find.bySemanticsLabel(RegExp('0 of 8 focus rounds today')),
      findsOne,
    );
  });

  testWidgets("the Clock face shows today's stored rounds", (tester) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: memoryPrefs({
        DailyStatsRepository.storageKey: '{"date":"2026-12-12","rounds":3}',
      }),
    );

    expect(dotsOnScreen(tester).rounds, 3);
    expect(
      find.bySemanticsLabel(RegExp('3 of 8 focus rounds today')),
      findsOne,
    );
  });
}
