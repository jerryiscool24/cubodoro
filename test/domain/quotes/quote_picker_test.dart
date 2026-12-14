import 'package:cubodoro/domain/quotes/quote_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

/// The daily quote picker (#53): one quote per local day, from an order
/// shuffled once per install, with no repeat within a year.
void main() {
  const count = 365;

  /// The quote picked on each of [days] local days in a row, as the app
  /// would, carrying the schedule over from day to day.
  List<int> quotesOver(int days, {int seed = 7}) {
    var schedule = QuoteSchedule.fresh(seed: seed);
    return [
      for (var day = 0; day < days; day++)
        (schedule = schedule.on(
          DateTime(2026, 12, 12 + day, 9),
        )).quoteFor(count),
    ];
  }

  test('picks the same quote all through a local day', () {
    final morning = QuoteSchedule.fresh(seed: 7)
        .on(DateTime(2026, 12, 12, 0, 1));
    final night = morning.on(DateTime(2026, 12, 12, 23, 59));

    expect(night.quoteFor(count), morning.quoteFor(count));
    expect(night, morning);
  });

  test('moves to another quote at local midnight', () {
    final today = QuoteSchedule.fresh(seed: 7).on(DateTime(2026, 12, 12, 23));
    final tomorrow = today.on(DateTime(2026, 12, 13, 0, 1));

    expect(tomorrow.quoteFor(count), isNot(today.quoteFor(count)));
    expect(tomorrow.lastQuoteDate, '2026-12-13');
  });

  test('repeats no quote within 365 days', () {
    final year = quotesOver(365);

    expect(year.toSet(), hasLength(365));
    expect(year, everyElement(inInclusiveRange(0, count - 1)));
  });

  test('days without a launch do not use up quotes', () {
    final today = QuoteSchedule.fresh(seed: 7).on(DateTime(2026, 12, 12));
    final weekLater = today.on(DateTime(2026, 12, 19));

    expect(weekLater.quoteIndex, today.quoteIndex + 1);
  });

  test('keeps the same order for the same seed', () {
    expect(quotesOver(30, seed: 42), quotesOver(30, seed: 42));
  });

  test('shuffles a different order for another seed', () {
    expect(quotesOver(30, seed: 42), isNot(quotesOver(30, seed: 43)));
  });

  test('shuffles rather than walking the list in order', () {
    expect(quotesOver(30), isNot(List.generate(30, (day) => day)));
  });

  test('starts over once every quote was shown', () {
    final days = quotesOver(count + 1);

    expect(days.last, days.first);
  });
}
