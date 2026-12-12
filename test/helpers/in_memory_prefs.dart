import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [SharedPreferencesAsync] kept in a map, so a test can write, read back
/// and hand the same storage to a "restarted" app.
///
/// Only string values are supported; add others as tests need them.
class InMemoryPrefs extends Fake implements SharedPreferencesAsync {
  /// What is stored, by key.
  final Map<String, String> values = {};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}
