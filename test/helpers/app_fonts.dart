import 'dart:convert';

import 'package:flutter/services.dart';

/// Loads every font family the app declares in `pubspec.yaml`, so text in a
/// test (a golden, say) renders in Space Grotesk and Inter instead of the
/// test font.
///
/// `flutter test` bundles the declared fonts but does not load them: this
/// reads the font manifest and loads each family through a [FontLoader].
Future<void> loadAppFonts() async {
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font
        in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
