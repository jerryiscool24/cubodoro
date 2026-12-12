import 'package:cubodoro/data/database/app_database.dart';
import 'package:drift/drift.dart';

/// One schema upgrade: from version `n` to `n + 1`.
typedef SchemaUpgrade = Future<void> Function(Migrator m, AppDatabase db);

/// The upgrade steps, keyed by the version they start from: the step at 1
/// upgrades a version 1 database to version 2.
///
/// Version 1 is the first schema, so there are none yet. Add the step for
/// each new version here; `dart run drift_dev make-migrations` writes the
/// typed per-version tables to use in it (`app_database.steps.dart`).
final Map<int, SchemaUpgrade> _upgrades = {};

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
