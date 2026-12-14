import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/backup_tables.dart';
import 'package:cubodoro/data/database/damaged_backup_exception.dart';
import 'package:cubodoro/data/database/migrations.dart';
import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/data/database/task_queries.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'damaged_backup_exception.dart';

/// Every table's rows as JSON values, keyed by table name (`faces`,
/// `plans`, `tasks`, `sessions`, `settings`).
///
/// Each row maps its column names (as in the schema, camelCase) to JSON
/// values: dates are ISO 8601 strings in UTC, enums their name.
typedef TableRows = Map<String, List<Map<String, Object?>>>;

/// The app's one local database: every table, behind plain Dart methods.
///
/// Built once in the composition root and handed to the repositories, which
/// are its only callers. This file and the migrations are the only code
/// that may use drift or SQL.
class DatabaseService {
  /// Opens the database over [executor].
  ///
  /// Before the first read or write, the Phase 1 values in `phase1Prefs`
  /// are migrated into it if they never were (see `migratePhase1`).
  ///
  /// Prefer [DatabaseService.onDevice] in the app and
  /// [DatabaseService.inMemory] in tests.
  new(QueryExecutor executor, {this._phase1Prefs})
    : _database = AppDatabase(executor);

  /// Opens the database file in the app's private storage, which device
  /// backups (iCloud, Android Auto Backup) include.
  factory onDevice({SharedPreferencesAsync? phase1Prefs}) => DatabaseService(
    driftDatabase(name: 'cubodoro'),
    phase1Prefs: phase1Prefs,
  );

  /// Opens an empty database that lives in memory and is lost on [close].
  factory inMemory({SharedPreferencesAsync? phase1Prefs}) =>
      DatabaseService(NativeDatabase.memory(), phase1Prefs: phase1Prefs);

  /// The schema version this build writes; an export carries it.
  int get schemaVersion => _database.schemaVersion;

  /// The day plans' tasks: reading, adding, changing and removing them.
  late final TaskQueries tasks = TaskQueries(() => _db);

  final AppDatabase _database;
  final SharedPreferencesAsync? _phase1Prefs;
  Future<AppDatabase>? _ready;
  bool _closed = false;

  /// The database, once the Phase 1 migration has run; a [StateError] once
  /// [close]d.
  Future<AppDatabase> get _db {
    if (_closed) throw StateError('The database is closed');
    return _ready ??= _open();
  }

  Future<AppDatabase> _open() async {
    if (_phase1Prefs case final prefs?) await migratePhase1(_database, prefs);
    return _database;
  }

  /// The duration faces the user has edited, in slot order; a slot never
  /// edited has none.
  Future<List<Face>> faces() async {
    final db = await _db;
    final rows = await (db.select(
      db.faces,
    )..orderBy([(face) => OrderingTerm(expression: face.position)])).get();
    return [for (final row in rows) ?_faceOf(row)];
  }

  /// Stores [face] in place of the face in its slot.
  Future<void> putFace(Face face) async {
    final db = await _db;
    final row = _rowOf(face);
    await db
        .into(db.faces)
        .insert(
          row,
          onConflict: DoUpdate((_) => row, target: [db.faces.position]),
        );
  }

  /// The stored value of the setting [key]; none if it was never set.
  Future<String?> setting(String key) async {
    final db = await _db;
    final row = await (db.select(
      db.settings,
    )..where((setting) => setting.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// Stores [value] as the setting [key], replacing any earlier value.
  Future<void> putSetting(String key, String value) async {
    final db = await _db;
    await db
        .into(db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(key: key, value: value),
        );
  }

  /// Adds [record] to the session log.
  Future<void> addSessionRecord(SessionRecord record) async {
    final db = await _db;
    await db.into(db.sessions).insert(_sessionRowOf(record));
  }

  /// The session records that ended from [from] up to but not including
  /// [to], in the order they ended.
  Future<List<SessionRecord>> sessionRecordsEnded({
    required DateTime from,
    required DateTime to,
  }) async {
    final db = await _db;
    final rows =
        await (db.select(db.sessions)
              ..where((session) => _endedWithin(session, from, to))
              ..orderBy([
                (session) => OrderingTerm(expression: session.endedAt),
                (session) => OrderingTerm(expression: session.id),
              ]))
            .get();
    return [for (final row in rows) ?_sessionRecordOf(row)];
  }

  /// How many [kind] session records ended with [outcome] from [from] up to
  /// but not including [to].
  Future<int> countSessionRecords({
    required FaceKind kind,
    required SessionOutcome outcome,
    required DateTime from,
    required DateTime to,
  }) async {
    final db = await _db;
    final count = db.sessions.id.count();
    final query = db.selectOnly(db.sessions)
      ..addColumns([count])
      ..where(
        _endedWithin(db.sessions, from, to) &
            db.sessions.outcome.equalsValue(outcome) &
            db.sessions.kind.equals(faceKindNames[kind]!),
      );
    return await query.map((row) => row.read(count)).getSingle() ?? 0;
  }

  /// The name of every table, in the order a backup lists them: each
  /// table after the tables it refers to.
  static final List<String> tableNames = [
    for (final table in backupTables) table.name,
  ];

  /// Every row of every table, each table in primary-key order.
  Future<TableRows> exportTables() async {
    final db = await _db;
    // One transaction, so the tables agree with each other.
    return await db.transaction(
      () async => {
        for (final table in backupTables) table.name: await table.export(db),
      },
    );
  }

  /// Replaces every row of every table with [tables], rows as
  /// [exportTables] gives them, written by a database at schema [version].
  ///
  /// The rows are first loaded into a scratch database at [version] and
  /// upgraded through the same migrations as an installed app, so a damaged
  /// row (a missing or wrongly typed field, a value out of range, a broken
  /// link) throws a [DamagedBackupException] before anything here changes.
  /// Then one transaction swaps them in; any other error is this database
  /// failing.
  ///
  /// This device's Phase 1 migration marker is kept, so the migration never
  /// runs again over imported data. Throws an [ArgumentError] for a
  /// [version] this build cannot read (see [canRestore]).
  Future<void> replaceTables(TableRows tables, {required int version}) async {
    final db = await _db;
    if (!canRestore(version)) {
      throw ArgumentError.value(version, 'version', 'Unreadable schema');
    }
    final rows = await stageBackup(
      tables,
      version,
      current: version == schemaVersion,
    );
    await db.transaction(() async {
      final migrated = await (db.select(
        db.settings,
      )..where((s) => s.key.equals(phase1MigratedKey))).getSingleOrNull();
      // Children first, so no foreign key is left dangling.
      for (final table in backupTables.reversed) {
        await table.deleteAll(db);
      }
      await db.batch((batch) {
        for (final table in backupTables) {
          table.insertAll(db, batch, rows[table]!);
        }
        if (migrated != null) {
          batch.insert(db.settings, migrated, mode: InsertMode.insertOrIgnore);
        }
      });
    });
  }

  /// Deletes every row of every table by dropping the tables and creating
  /// them again at [schemaVersion], as on a fresh install.
  ///
  /// One transaction: if it fails, nothing changes.
  Future<void> deleteAll() async {
    final db = await _db;
    await db.transaction(db.recreateTables);
  }

  /// Whether a backup written at schema [version] can be restored by this
  /// build: the current version, or an older one it has a loader for.
  bool canRestore(int version) =>
      version == schemaVersion ||
      (version >= 1 && version < schemaVersion && canStageOlderBackup(version));

  /// Closes the database. Nothing can be read or written afterwards.
  Future<void> close() async {
    _closed = true;
    await _database.close();
  }
}

FacesCompanion _rowOf(Face face) => FacesCompanion.insert(
  position: face.slot.index,
  kind: faceKindNames[face.kind]!,
  minutes: face.minutes,
  label: face.label,
  ringColor: face.ringColor,
);

/// The [FaceKind] stored as [name]; none for `clock` or anything else.
FaceKind? _kindOf(String name) => switch (name) {
  'focus' => FaceKind.focus,
  'break' => FaceKind.breakTime,
  _ => null,
};

Face? _faceOf(FaceRow row) {
  final kind = _kindOf(row.kind);
  if (kind == null || row.position < 1 || row.position > 5) return null;
  return Face(
    slot: FaceSlot.values[row.position],
    minutes: row.minutes,
    label: row.label,
    ringColor: row.ringColor,
    kind: kind,
  );
}

Expression<bool> _endedWithin(
  $SessionsTable session,
  DateTime from,
  DateTime to,
) =>
    session.endedAt.isBiggerOrEqualValue(from.toUtc()) &
    session.endedAt.isSmallerThanValue(to.toUtc());

/// `sessions.faceId` holds the face's slot index, not a `faces.id` (see
/// `Sessions.faceId`).
SessionsCompanion _sessionRowOf(SessionRecord record) =>
    SessionsCompanion.insert(
      faceId: record.slot.index,
      kind: faceKindNames[record.kind]!,
      taskId: Value(record.taskId),
      startedAt: record.startedAt,
      endedAt: record.endedAt,
      plannedSeconds: record.planned.inSeconds,
      outcome: record.outcome,
    );

SessionRecord? _sessionRecordOf(SessionRecordRow row) {
  final kind = _kindOf(row.kind);
  if (kind == null || row.faceId < 0 || row.faceId >= FaceSlot.values.length) {
    return null;
  }
  return SessionRecord(
    slot: FaceSlot.values[row.faceId],
    kind: kind,
    taskId: row.taskId,
    startedAt: row.startedAt,
    endedAt: row.endedAt,
    planned: Duration(seconds: row.plannedSeconds),
    outcome: row.outcome,
  );
}
