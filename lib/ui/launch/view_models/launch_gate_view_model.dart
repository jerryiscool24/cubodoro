import 'dart:async';

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/shown_today_repository.dart';
import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:flutter/foundation.dart';

/// Decides the app's first screens: each [DailyScreen] not yet shown
/// today, in order, then the cube.
///
/// A screen counts as shown as soon as it opens, so a relaunch the same
/// day never shows it again, even if the app was closed on it.
class LaunchGateViewModel extends ChangeNotifier {
  /// Starts deciding at once from [_shownToday], leaving out the daily
  /// quote if it is turned off in [_settings], and decides again from the
  /// start each time [dataDeleted] fires, as on a fresh install.
  new({
    required this._shownToday,
    required this._settings,
    Stream<void>? dataDeleted,
  }) {
    _restarting = dataDeleted?.listen((_) => _restart());
    unawaited(_decide());
  }

  final ShownTodayRepository _shownToday;
  final SettingsRepository _settings;
  StreamSubscription<void>? _restarting;

  List<DailyScreen> _due = const [];
  bool _decided = false;
  bool _disposed = false;

  /// Whether the gate is still reading which screens are due; nothing is
  /// shown until it knows.
  bool get deciding => !_decided;

  /// The daily screen to show now; null once there are none left (or
  /// while [deciding]), when the cube shows.
  DailyScreen? get screen => _decided && _due.isNotEmpty ? _due.first : null;

  /// Moves on from the daily screen showing now to the next one due, or to
  /// the cube.
  void next() {
    if (_due.isEmpty) return;
    _due = _due.sublist(1);
    _opened();
    notifyListeners();
  }

  /// Hides every screen while deciding again which are due.
  void _restart() {
    _due = const [];
    _decided = false;
    notifyListeners();
    unawaited(_decide());
  }

  Future<void> _decide() async {
    final due = [
      for (final screen in DailyScreen.values)
        if (!await _shownToday.isShownToday(screen) &&
            (screen != DailyScreen.quote || await _settings.loadDailyQuote()))
          screen,
    ];
    if (_disposed) return;
    _due = due;
    _decided = true;
    _opened();
    notifyListeners();
  }

  /// Records the screen showing now as shown today.
  void _opened() {
    if (screen case final screen?) {
      unawaited(_shownToday.markShownToday(screen));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_restarting?.cancel());
    super.dispose();
  }
}
