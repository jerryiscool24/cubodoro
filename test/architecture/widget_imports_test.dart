import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Matches imports and exports of the data layer: repositories and
/// services.
final _dataImport = RegExp(
  r'''^\s*(import|export)\s+['"]package:cubodoro/data/''',
);

void main() {
  test('no widget under lib/ui/ imports a repository or service', () {
    final offenders = <String>[];
    final widgetFiles = Directory('lib/ui')
        .listSync(recursive: true)
        .whereType<File>()
        .map((file) => file.path.replaceAll(r'\', '/'))
        .where((path) => path.contains('/widgets/') && path.endsWith('.dart'));

    for (final path in widgetFiles) {
      final lines = File(path).readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_dataImport.hasMatch(lines[i])) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Widgets talk only to their view model. Reach the data layer '
          'through one, wired in lib/config/dependencies.dart.',
    );
  });
}
