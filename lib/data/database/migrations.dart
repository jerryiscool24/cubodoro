import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// One schema upgrade: from version `n` to `n + 1`.
typedef SchemaUpgrade = Future<void> Function(Migrator m, AppDatabase db);

/// The upgrade steps, keyed by the version they start from: the step at 1
/// upgrades a version 1 database to version 2.
///
/// Version 1 is the first schema, so there are none yet. Add the step for
/// each new version here; `dart run drift_dev make-migrations` writes the
/// typed per-version tables to use in it (`app_database.steps.dart`).
final Map<int, SchemaUpgrade> _upgrades = {};

/// How to stage a backup written at an older schema version, keyed by that
/// version: given the backup's rows, the setup that creates that version's
/// tables in a fresh SQLite database, inserts the rows and sets
/// `PRAGMA user_version` to the version.
///
/// Opening an [AppDatabase] over the staged database then runs the same
/// [_upgrades] an installed app would, so a backup is never upgraded by
/// separate code. Version 1 is the first schema, so there are none yet. When
/// version `n + 1` ships, add the loader for `n` here, creating its tables
/// from the per-version schema that `dart run drift_dev make-migrations`
/// writes.
final Map<int, DatabaseSetup Function(TableRows tables)> _olderBackups = {};

/// The setup that stages [tables], rows of a backup written at the older
/// schema [version] (see [_olderBackups]); null if this build cannot read
/// that version.
DatabaseSetup? olderBackupSetup(int version, TableRows tables) =>
    _olderBackups[version]?.call(tables);

/// Whether this build can stage a backup written at the older schema
/// [version] (see [_olderBackups]).
bool canStageOlderBackup(int version) => _olderBackups.containsKey(version);

/// How [db] is created at its `schemaVersion` and upgraded to it from any
/// earlier version, one step at a time.
MigrationStrategy migrationStrategy(AppDatabase db) => MigrationStrategy(
  onCreate: (m) => m.createAll(),
  onUpgrade: (m, from, to) async {
    for (var version = from; version < to; version++) {
      final upgrade = _upgrades[version];
      if (upgrade == null) {
        throw StateError('No upgrade from schema $version to ${version + 1}');
      }
      await upgrade(m, db);
    }
  },
  beforeOpen: (_) => db.customStatement('PRAGMA foreign_keys = ON'),
);
