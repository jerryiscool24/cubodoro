import 'dart:convert';
import 'dart:math';

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/quote.dart';
import 'package:cubodoro/domain/quotes/quote_schedule.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The bundled quotes, and which one is today's.
///
/// The quotes ship in the app ([assetKey]); nothing is fetched. Which one
/// shows each day follows the install's [QuoteSchedule], kept in the
/// settings through [SettingsRepository].
class QuoteRepository {
  /// Creates the repository over the app's [_bundle], keeping the schedule
  /// in [_settings] and reading today from [_clock]. A new install's quote
  /// order is seeded from [random] (secure randomness by default).
  new({
    required this._bundle,
    required this._settings,
    required this._clock,
    Random? random,
  }) : _random = random ?? Random.secure();

  /// The asset holding the quotes, built by `tool/quotes/build_quotes.dart`.
  static const assetKey = 'assets/quotes/quotes.json';

  final AssetBundle _bundle;
  final SettingsRepository _settings;
  final Clock _clock;
  final Random _random;

  /// Today's quote, the same all day; the next one in the install's order
  /// on the next day a quote is asked for.
  ///
  /// Null if the quotes cannot be read, so the app goes on without one.
  Future<Quote?> todaysQuote() async {
    try {
      // Decoded here rather than by loadString, which hands an asset this
      // size to another isolate: a few milliseconds, once a day.
      final bytes = await _bundle.load(assetKey);
      final quotes = Quote.listFromJson(
        utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
      );
      if (quotes.isEmpty) return null;
      final stored = await _settings.loadQuoteSchedule();
      final schedule = (stored ?? QuoteSchedule.fresh(seed: _newSeed())).on(
        _clock.now(),
      );
      if (schedule != stored) await _settings.saveQuoteSchedule(schedule);
      return quotes[schedule.quoteFor(quotes.length)];
    } on Object catch (error) {
      debugPrint('QuoteRepository: no quote today ($error)');
      return null;
    }
  }

  int _newSeed() => _random.nextInt(1 << 32);
}
