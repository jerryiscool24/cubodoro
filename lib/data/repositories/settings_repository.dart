import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The single source of truth for the app's settings.
///
/// Each setting is stored under its own key. Until the user changes one,
/// nothing is stored and its default is returned.
class SettingsRepository {
  /// Creates the repository over the given key-value storage.
  const new({required this._prefs});

  /// The storage key holding whether auto cycle is on.
  static const autoCycleKey = 'autoCycle';

  final SharedPreferencesAsync _prefs;

  /// Whether a finished focus session rolls the cube to a break face.
  ///
  /// On by default. Unreadable storage falls back to the default rather than
  /// failing the cube.
  Future<bool> loadAutoCycle() async {
    try {
      return await _prefs.getBool(autoCycleKey) ?? true;
    } on Object catch (error) {
      debugPrint('SettingsRepository: falling back to auto cycle on ($error)');
      return true;
    }
  }

  /// Stores whether auto cycle is on.
  Future<void> saveAutoCycle(bool on) => _prefs.setBool(autoCycleKey, on);
}
