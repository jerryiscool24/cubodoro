import 'package:mocktail/mocktail.dart';

import 'mocks.dart';

/// Preferences that keep string values in memory, so a test can write,
/// then read back what was written (as across an app restart, by building
/// a second repository over the same preferences).
///
/// Starts empty, as on a fresh install, unless given [initial] values.
MockSharedPreferencesAsync memoryPrefs([Map<String, String>? initial]) {
  final store = <String, String>{...?initial};
  final prefs = MockSharedPreferencesAsync();
  when(() => prefs.getString(any())).thenAnswer(
    (invocation) async => store[invocation.positionalArguments.first],
  );
  when(() => prefs.setString(any(), any())).thenAnswer((invocation) async {
    final [key as String, value as String] = invocation.positionalArguments;
    store[key] = value;
  });
  return prefs;
}
