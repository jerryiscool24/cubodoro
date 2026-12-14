import 'dart:async';
import 'dart:convert';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:flutter/foundation.dart';

/// The single source of truth for backups of all the app's data as one
/// JSON file: exporting them and restoring them.
///
/// The file is one JSON object: `app` (always `cubodoro`), the
/// `schemaVersion` of the database that wrote it, then one array of rows
/// per table (`faces`, `plans`, `tasks`, `sessions`, `settings`). Dates in
/// rows are ISO 8601 strings in UTC.
class BackupRepository {
  /// Creates the repository over the app's [_database], naming files by
  /// the local date on [_clock].
  new({required this._database, required this._clock});

  /// The value of a backup's `app` field.
  static const app = 'cubodoro';

  final DatabaseService _database;
  final Clock _clock;
  final _replaced = StreamController<void>.broadcast();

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

  /// What [file] holds: a [Backup] this build can [restore], a
  /// [NewerBackup] written by a newer version of the app, an [OlderBackup]
  /// written by a version too old for this build to upgrade, or
  /// [NotABackup].
  ///
  /// Only the file's outline is checked here; [restore] checks every row.
  BackupCheck check(FileData file) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(file.bytes));
    } on FormatException {
      return const NotABackup();
    }
    if (json is! Map<String, Object?> ||
        json['app'] != app ||
        json['schemaVersion'] is! int) {
      return const NotABackup();
    }
    final version = json['schemaVersion']! as int;
    if (version > _database.schemaVersion) return NewerBackup._(version);
    if (version < 1) return const NotABackup();
    if (!_database.canRestore(version)) return OlderBackup._(version);
    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in DatabaseService.tableNames) {
      final rows = json[table];
      if (rows is! List || rows.any((row) => row is! Map<String, Object?>)) {
        return const NotABackup();
      }
      tables[table] = rows.cast<Map<String, Object?>>();
    }
    return Backup._(schemaVersion: version, tables: tables);
  }

  /// Replaces all the app's data with [backup]'s, upgrading it from an
  /// older schema version on the way.
  ///
  /// Completes with how it went, never throwing: a damaged backup (a
  /// missing or wrongly typed field, a value out of range) is
  /// [RestoreResult.damaged], and a database that fails is
  /// [RestoreResult.failed]. Either way nothing changes. After a restore,
  /// [replaced] fires.
  Future<RestoreResult> restore(Backup backup) async {
    try {
      await _database.replaceTables(
        backup._tables,
        version: backup.schemaVersion,
      );
    } on DamagedBackupException catch (error) {
      debugPrint('BackupRepository: damaged backup ($error)');
      return RestoreResult.damaged;
    } on Object catch (error) {
      debugPrint('BackupRepository: restore failed ($error)');
      return RestoreResult.failed;
    }
    _replaced.add(null);
    return RestoreResult.restored;
  }

  /// Fires after each [restore] that replaced the app's data, so whatever
  /// shows it can load it again.
  Stream<void> get replaced => _replaced.stream;

  /// Stops [replaced].
  Future<void> dispose() => _replaced.close();
}

/// What a file picked for import holds ([BackupRepository.check]).
sealed class BackupCheck {
  const new();
}

/// A Cubodoro backup this build can restore ([BackupRepository.restore]).
final class Backup extends BackupCheck {
  const new _({required this.schemaVersion, required this._tables});

  /// The schema version of the database that wrote the backup.
  final int schemaVersion;

  final TableRows _tables;
}

/// A Cubodoro backup from a newer version of the app, which this build
/// cannot read: the user has to update the app first.
final class NewerBackup extends BackupCheck {
  const new _(this.schemaVersion);

  /// The schema version of the database that wrote the backup.
  final int schemaVersion;
}

/// A Cubodoro backup from a version of the app so old that this build can
/// no longer upgrade it.
final class OlderBackup extends BackupCheck {
  const new _(this.schemaVersion);

  /// The schema version of the database that wrote the backup.
  final int schemaVersion;
}

/// A file that is not a Cubodoro backup, or a damaged one.
final class NotABackup extends BackupCheck {
  /// The one way a file can be no backup.
  const new();
}

/// How a [BackupRepository.restore] ended.
enum RestoreResult {
  /// The backup replaced all the app's data.
  restored,

  /// A row of the backup is damaged; nothing changed.
  damaged,

  /// The database failed; nothing changed.
  failed,
}

/// The local calendar date of [time], `YYYY-MM-DD`.
String _localDate(DateTime time) {
  String twoDigits(int value) => '$value'.padLeft(2, '0');
  return '${time.year.toString().padLeft(4, '0')}-'
      '${twoDigits(time.month)}-${twoDigits(time.day)}';
}
