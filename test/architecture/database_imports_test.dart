import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The database service and its migrations: the only code that may use
/// drift or SQL.
const _databaseDir = 'lib/data/database/';

/// Matches imports and exports of drift, SQLite or their Flutter glue.
final _sqlImport = RegExp(
  r'''^\s*(import|export)\s+['"]package:'''
  r'(drift|drift_flutter|sqlite3|sqlite3_flutter_libs|sqflite)\b',
);

void main() {
  test('only lib/data/database/ imports drift or SQLite', () {
    final offenders = <String>[];
    final dartFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .map((file) => file.path.replaceAll(r'\', '/'))
        .where((path) => path.endsWith('.dart'))
        .where((path) => !path.startsWith(_databaseDir));

    for (final path in dartFiles) {
      final lines = File(path).readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_sqlImport.hasMatch(lines[i])) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Storage has one owner: reach the database through a repository, '
          'and add any query to DatabaseService.',
    );
  });
}
