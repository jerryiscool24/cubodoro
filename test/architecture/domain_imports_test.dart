import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The pure domain layer: models and cube maths, with no Flutter in sight.
const _domainDir = 'lib/domain';

/// Matches imports and exports of Flutter, its UI libraries or `dart:ui`.
final _flutterImport = RegExp(
  r'''^\s*(import|export)\s+['"]'''
  r'(package:(flutter|flutter_\w+|material_ui|cupertino_ui)/|dart:ui\b)',
);

void main() {
  test('nothing under lib/domain/ imports Flutter', () {
    final offenders = <String>[];
    final dartFiles = Directory(_domainDir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

    for (final file in dartFiles) {
      final path = file.path.replaceAll(r'\', '/');
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_flutterImport.hasMatch(lines[i])) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'The domain layer is pure Dart. Move Flutter-dependent code to '
          'lib/ui/ or lib/data/.',
    );
  });
}
