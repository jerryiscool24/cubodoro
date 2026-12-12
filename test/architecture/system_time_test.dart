import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The one file in `lib/` allowed to read the system time.
const _clockFile = 'lib/data/services/system_clock.dart';

/// Matches calls and tear-offs such as `DateTime.now()` or `DateTime.now`.
final _systemTimeRead = RegExp(r'DateTime\s*\.\s*now\b');

void main() {
  test('DateTime.now is read only inside the system Clock', () {
    final offenders = <String>[];
    final dartFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

    for (final file in dartFiles) {
      final path = file.path.replaceAll(r'\', '/');
      if (path == _clockFile) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_systemTimeRead.hasMatch(lines[i])) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Inject a Clock instead of reading the system time directly. '
          'Only $_clockFile may call DateTime.now.',
    );
  });

  test('the system Clock exists where the check expects it', () {
    expect(File(_clockFile).readAsStringSync(), contains('DateTime.now()'));
  });
}
