import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:meta/meta.dart';

/// Which bundled quote the daily quote shows: one per local day, walking an
/// order shuffled once per install, so no quote repeats until all of them
/// were shown (a year, with at least 365 quotes).
///
/// [seed] fixes the install's order; [quoteIndex] is the place in it,
/// moving on once per local day a quote is shown ([lastQuoteDate]). Days
/// without one use up nothing. All three are stored in the settings.
@immutable
final class QuoteSchedule {
  /// Creates the schedule at [quoteIndex] in the order of [seed], last moved
  /// on [lastQuoteDate] (`YYYY-MM-DD`, see [localDateKey]).
  const new({
    required this.seed,
    required this.lastQuoteDate,
    required this.quoteIndex,
  });

  /// A new install's schedule over the order of [seed], before its first
  /// quote.
  factory fresh({required int seed}) =>
      QuoteSchedule(seed: seed, lastQuoteDate: null, quoteIndex: -1);

  /// Fixes the install's shuffled order.
  final int seed;

  /// The local date of the last quote shown; null before the first.
  final String? lastQuoteDate;

  /// The last quote's place in the shuffled order, counting up forever;
  /// -1 before the first.
  final int quoteIndex;

  /// The schedule on the local day of [now]: unchanged if a quote was
  /// already picked that day, otherwise moved on to the next quote.
  QuoteSchedule on(DateTime now) {
    final today = localDateKey(now);
    if (today == lastQuoteDate) return this;
    return QuoteSchedule(
      seed: seed,
      lastQuoteDate: today,
      quoteIndex: quoteIndex + 1,
    );
  }

  /// The position, in a list of [count] quotes, of the quote at
  /// [quoteIndex].
  int quoteFor(int count) {
    RangeError.checkValueInInterval(count, 1, 1 << 30, 'count');
    return _shuffled(count)[quoteIndex.clamp(0, 1 << 52) % count];
  }

  /// 0 to [count] - 1 in the order of [seed]: a Fisher-Yates shuffle over
  /// its own generator, so the order stays the same across Dart versions.
  List<int> _shuffled(int count) {
    final order = List.generate(count, (index) => index);
    var state = seed & _mask;
    for (var last = count - 1; last > 0; last--) {
      state = _next(state);
      final pick = state % (last + 1);
      final swap = order[last];
      order[last] = order[pick];
      order[pick] = swap;
    }
    return order;
  }

  @override
  bool operator ==(Object other) =>
      other is QuoteSchedule &&
      other.seed == seed &&
      other.lastQuoteDate == lastQuoteDate &&
      other.quoteIndex == quoteIndex;

  @override
  int get hashCode => Object.hash(seed, lastQuoteDate, quoteIndex);
}

const _mask = 0xFFFFFFFF;

/// One step of a 32-bit xorshift generator (Marsaglia), never 0 unless
/// started at 0, which is nudged to 1.
int _next(int state) {
  var x = state == 0 ? 1 : state;
  x ^= (x << 13) & _mask;
  x ^= x >> 17;
  x ^= (x << 5) & _mask;
  return x & _mask;
}
