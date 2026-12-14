import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/database/migrations.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// The one list of tables a backup holds, each after the tables it refers
/// to; `DatabaseService.tableNames` reads its names from here.
final List<BackupTable> backupTables = [
  BackupTable($FacesTable.$name, (db) => db.faces, FaceRow.fromJson),
  BackupTable($PlansTable.$name, (db) => db.plans, PlanRow.fromJson),
  BackupTable($TasksTable.$name, (db) => db.tasks, TaskRow.fromJson),
  BackupTable(
    $SessionsTable.$name,
    (db) => db.sessions,
    SessionRecordRow.fromJson,
  ),
  BackupTable($SettingsTable.$name, (db) => db.settings, SettingRow.fromJson),
];

/// [tables], JSON rows written at schema [version], loaded into a scratch
/// database at that version, upgraded to this build's schema and read
/// back; [current] when [version] is this build's.
///
/// Throws a [DamagedBackupException] for rows that cannot be loaded or
/// upgraded.
Future<Map<BackupTable, List<DataClass>>> stageBackup(
  TableRows tables,
  int version, {
  required bool current,
}) async {
  final setup = current ? null : olderBackupSetup(version, tables);
  final staging = AppDatabase(NativeDatabase.memory(setup: setup));
  try {
    if (current) await _insertRows(staging, tables);
    return {for (final table in backupTables) table: await table.all(staging)};
  } on Object catch (error) {
    throw DamagedBackupException(error);
  } finally {
    await staging.close();
  }
}

/// Inserts [tables], JSON rows at the current schema, into [db].
Future<void> _insertRows(AppDatabase db, TableRows tables) {
  final rows = {
    for (final table in backupTables)
      table: table.decode(
        tables[table.name] ?? (throw FormatException('No ${table.name}')),
      ),
  };
  return db.batch((batch) {
    for (final table in backupTables) {
      // rows was just built with every one of backupTables.
      table.insertAll(db, batch, rows[table]!);
    }
  });
}

/// One table as a backup holds it: its name, and how its rows are read,
/// written and turned to and from JSON.
final class BackupTable<T extends Table, R extends DataClass> {
  /// The table [name], which [_table] reads from a database, its rows read
  /// from JSON by [_fromJson].
  const new(this.name, this._table, this._fromJson);

  /// The table's name, as the backup's key for its rows.
  final String name;

  final TableInfo<T, R> Function(AppDatabase db) _table;
  final R Function(Map<String, dynamic> json, {ValueSerializer? serializer})
  _fromJson;

  /// Every row of the table in [db], in primary-key order.
  Future<List<R>> all(AppDatabase db) {
    final table = _table(db);
    return (db.select(table)..orderBy([
          for (final column in table.$primaryKey)
            (_) => OrderingTerm(expression: column),
        ]))
        .get();
  }

  /// Every row of the table in [db] as JSON, in primary-key order.
  Future<List<Map<String, Object?>>> export(AppDatabase db) async => [
    for (final row in await all(db)) row.toJson(serializer: _backupSerializer),
  ];

  /// The rows held as JSON in [json].
  List<R> decode(List<Map<String, Object?>> json) => [
    for (final row in json) _fromJson(row, serializer: _backupSerializer),
  ];

  /// Adds inserting [rows] into the table in [db] to [batch].
  void insertAll(AppDatabase db, Batch batch, List<DataClass> rows) =>
      batch.insertAll(_table(db), rows.cast<Insertable<R>>());

  /// Deletes every row of the table in [db].
  Future<void> deleteAll(AppDatabase db) => db.delete(_table(db)).go();
}

/// How rows become JSON in a backup: drift's defaults, except dates, which
/// are ISO 8601 strings in UTC rather than epoch milliseconds.
const _backupSerializer = _BackupSerializer();

class _BackupSerializer extends ValueSerializer {
  const new();

  static const _defaults = ValueSerializer.defaults();

  @override
  Object? toJson<T>(T value) => switch (value) {
    final DateTime time => time.toUtc().toIso8601String(),
    _ => _defaults.toJson<T>(value),
  };

  @override
  T fromJson<T>(dynamic json) {
    if (_typeOf<T>() == DateTime || _typeOf<T>() == _typeOf<DateTime?>()) {
      return (json == null ? null : DateTime.parse(json as String).toUtc())
          as T;
    }
    return _defaults.fromJson<T>(json);
  }
}

Type _typeOf<T>() => T;
