import 'package:mocktail/mocktail.dart';

import 'mocks.dart';

/// Preferences that keep string, bool and int values in memory, so a test
/// can write, then read back what was written (as across an app restart, by
/// building a second repository over the same preferences), and forget it
/// on `clear`.
///
/// Starts empty, as on a fresh install, unless given [initial] values.
MockSharedPreferencesAsync memoryPrefs([Map<String, Object>? initial]) {
  final store = <String, Object>{...?initial};
  final prefs = MockSharedPreferencesAsync();
  when(() => prefs.getString(any())).thenAnswer(
    (invocation) async =>
        store[invocation.positionalArguments.first] as String?,
  );
  when(() => prefs.setString(any(), any())).thenAnswer((invocation) async {
    final [key as String, value as String] = invocation.positionalArguments;
    store[key] = value;
  });
  when(() => prefs.getBool(any())).thenAnswer(
    (invocation) async => store[invocation.positionalArguments.first] as bool?,
  );
  when(() => prefs.setBool(any(), any())).thenAnswer((invocation) async {
    final [key as String, value as bool] = invocation.positionalArguments;
    store[key] = value;
  });
  when(() => prefs.getInt(any())).thenAnswer(
    (invocation) async => store[invocation.positionalArguments.first] as int?,
  );
  when(() => prefs.setInt(any(), any())).thenAnswer((invocation) async {
    final [key as String, value as int] = invocation.positionalArguments;
    store[key] = value;
  });
  when(() => prefs.clear(allowList: any(named: 'allowList')))
      .thenAnswer((invocation) async {
        final allowList = invocation.namedArguments[#allowList] as Set<String>?;
        if (allowList == null) {
          store.clear();
        } else {
          store.removeWhere((key, _) => allowList.contains(key));
        }
      });
  return prefs;
}
