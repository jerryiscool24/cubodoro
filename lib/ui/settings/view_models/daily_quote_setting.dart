import 'dart:async';

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:flutter/foundation.dart';

/// The Settings toggle of the daily quote: whether it shows on the first
/// launch of each day.
class DailyQuoteSetting extends ChangeNotifier {
  /// Reads the setting from [_settings] at once, and again each time
  /// [dataReplaced] fires (after an import).
  new({required this._settings, Stream<void>? dataReplaced}) {
    _reloading = dataReplaced?.listen((_) => _load());
    unawaited(_load());
  }

  final SettingsRepository _settings;
  StreamSubscription<void>? _reloading;
  bool _isOn = true;
  bool _disposed = false;

  /// Whether the daily quote shows; on until read otherwise.
  bool get isOn => _isOn;

  /// Turns the daily quote on or off, and stores it.
  Future<void> setOn(bool on) async {
    _isOn = on;
    notifyListeners();
    await _settings.saveDailyQuote(on);
  }

  Future<void> _load() async {
    final on = await _settings.loadDailyQuote();
    if (_disposed) return;
    _isOn = on;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_reloading?.cancel());
    super.dispose();
  }
}
