import 'dart:async';
import 'dart:ui';

import 'package:cubodoro/data/repositories/quote_repository.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/domain/models/quote.dart';
import 'package:flutter/foundation.dart';

/// Makes the view model of one showing of the daily quote; provided by the
/// composition root.
typedef CreateQuote = QuoteViewModel Function();

/// The daily quote screen's state: today's quote, once read, and sharing
/// it.
class QuoteViewModel extends ChangeNotifier {
  /// Starts reading today's quote from [_quotes] at once; shares through
  /// [_fileShare].
  new({required this._quotes, required this._fileShare}) {
    unawaited(_load());
  }

  final QuoteRepository _quotes;
  final FileShareService _fileShare;

  Quote? _quote;
  bool _loaded = false;
  bool _disposed = false;

  /// Today's quote; null while [loading], or if there is none today.
  Quote? get quote => _quote;

  /// Whether today's quote is still being read.
  bool get loading => !_loaded;

  /// Offers [text], the quote as the user shares it, to the share sheet,
  /// pointing at [origin]. Completes with false if the sheet failed to
  /// open.
  Future<bool> share(String text, {Rect? origin}) async {
    try {
      await _fileShare.shareText(text, origin: origin);
      return true;
    } on Object catch (error) {
      debugPrint('QuoteViewModel: sharing failed ($error)');
      return false;
    }
  }

  Future<void> _load() async {
    final quote = await _quotes.todaysQuote();
    if (_disposed) return;
    _quote = quote;
    _loaded = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
