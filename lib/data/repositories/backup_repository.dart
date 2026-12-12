import 'dart:convert';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/file_share_service.dart';

/// The single source of truth for backups: all the app's data as one JSON
/// file.
///
/// The file is one JSON object: `app` (always `cubodoro`), the
/// `schemaVersion` of the database that wrote it, then one array of rows
/// per table (`faces`, `plans`, `tasks`, `sessions`, `settings`). Dates in
/// rows are ISO 8601 strings in UTC.
class BackupRepository {
  /// Creates the repository over the app's [_database], naming files by
  /// the local date on [_clock].
  const new({required this._database, required this._clock});

  /// The value of a backup's `app` field.
  static const app = 'cubodoro';

  final DatabaseService _database;
  final Clock _clock;

  /// Every row of every table, as a backup file named after today's local
  /// date: `cubodoro-backup-YYYY-MM-DD.json`.
  Future<FileData> exportFile() async {
    final backup = {
      'app': app,
      'schemaVersion': _database.schemaVersion,
      ...await _database.exportTables(),
    };
    return FileData(
      name: 'cubodoro-backup-${_localDate(_clock.now())}.json',
      bytes: utf8.encode(const JsonEncoder.withIndent('  ').convert(backup)),
    );
  }
}

/// The local calendar date of [time], `YYYY-MM-DD`.
String _localDate(DateTime time) {
  String twoDigits(int value) => '$value'.padLeft(2, '0');
  return '${time.year.toString().padLeft(4, '0')}-'
      '${twoDigits(time.month)}-${twoDigits(time.day)}';
}
