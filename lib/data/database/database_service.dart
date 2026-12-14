import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/migrations.dart';
import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  /// The tasks of the plan of [date] (`YYYY-MM-DD`), by order; none if
  /// nothing is planned that day.
  Future<List<Task>> tasksOn(String date) async {
    final db = await _db;
    final rows =
        await (db.select(db.tasks)
              ..where((task) => task.planDate.equals(date))
              ..orderBy([(task) => OrderingTerm(expression: task.order)]))
            .get();
    return [for (final row in rows) ?_taskOf(row)];
  }

  /// Stores [task] in the plan of [date], making the plan (as made at
  /// [createdAt]) if the day has none, and returns it with its new id.
  Future<Task> addTask(
    String date,
    Task task, {
    required DateTime createdAt,
  }) async {
    final db = await _db;
    return await db.transaction(() async {
      await db
          .into(db.plans)
          .insert(
            PlansCompanion.insert(date: date, createdAt: createdAt),
            mode: InsertMode.insertOrIgnore,
          );
      final id = await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              planDate: date,
              order: task.order,
              title: task.title,
              estimate: task.estimate,
              status: task.status.name,
              carriedFrom: Value(task.carriedFrom),
            ),
          );
      return task.copyWith(id: id);
    });
  }

  /// Stores [task] in place of the stored task with its id.
  Future<void> updateTask(Task task) async {
    final db = await _db;
    await (db.update(db.tasks)..where((row) => row.id.equals(task.id!))).write(
      TasksCompanion(
        order: Value(task.order),
        title: Value(task.title),
        estimate: Value(task.estimate),
        status: Value(task.status.name),
        carriedFrom: Value(task.carriedFrom),
      ),
    );
  }

  /// Stores [task] in the plan of [date] as [addTask] does, and marks the
  /// stored task with [originalId], which it was carried over from,
  /// carried. Both happen or neither does.
  Future<Task> addCarriedTask(
    String date,
    Task task, {
    required int originalId,
    required DateTime createdAt,
  }) async {
    final db = await _db;
    return await db.transaction(() async {
      final added = await addTask(date, task, createdAt: createdAt);
      await (db.update(db.tasks)..where((row) => row.id.equals(originalId)))
          .write(TasksCompanion(status: Value(TaskStatus.carried.name)));
      return added;
    });
  }

  /// The open tasks of the plans from [from] up to, not including, [to]
  /// (both `YYYY-MM-DD`), each with its plan's date: by date, then order.
  Future<List<({String date, Task task})>> openTasksBetween(
    String from,
    String to,
  ) async {
    final db = await _db;
    final rows =
        await (db.select(db.tasks)
              ..where(
                (task) =>
                    task.status.equals(TaskStatus.open.name) &
                    task.planDate.isBiggerOrEqualValue(from) &
                    task.planDate.isSmallerThanValue(to),
              )
              ..orderBy([
                (task) => OrderingTerm(expression: task.planDate),
                (task) => OrderingTerm(expression: task.order),
              ]))
            .get();
    return [
      for (final row in rows)
        if (_taskOf(row) case final task?) (date: row.planDate, task: task),
    ];
  }

  /// Marks every open task of the plans before [date] (`YYYY-MM-DD`)
  /// expired.
  Future<void> expireOpenTasksBefore(String date) async {
    final db = await _db;
    await (db.update(db.tasks)..where(
          (task) =>
              task.status.equals(TaskStatus.open.name) &
              task.planDate.isSmallerThanValue(date),
        ))
        .write(TasksCompanion(status: Value(TaskStatus.expired.name)));
  }

  /// How many completed focus rounds are logged against each of [taskIds];
  /// a task with none is left out.
  Future<Map<int, int>> completedFocusRoundsOn(Iterable<int> taskIds) async {
    final db = await _db;
    final sessions = db.sessions;
    final count = sessions.id.count();
    final query = db.selectOnly(sessions)
      ..addColumns([sessions.taskId, count])
      ..where(
        sessions.taskId.isIn(taskIds) &
            sessions.outcome.equalsValue(SessionOutcome.completed) &
            sessions.kind.equals(faceKindNames[FaceKind.focus]!),
      )
      ..groupBy([sessions.taskId]);
    return {
      for (final row in await query.get())
        row.read(sessions.taskId)!: row.read(count) ?? 0,
    };
  }

  /// Deletes the task with [id], moving the tasks after it in its plan up
  /// one place so the order has no gap.
  ///
  /// A task carried over from an earlier plan puts its original, the
  /// carried task of that plan with the same title, back to open, so it is
  /// offered again.
  Future<void> removeTask(int id) async {
    final db = await _db;
    await db.transaction(() async {
      final row = await (db.select(
        db.tasks,
      )..where((task) => task.id.equals(id))).getSingleOrNull();
      if (row == null) return;
      await (db.delete(db.tasks)..where((task) => task.id.equals(id))).go();
      if (row.carriedFrom case final from?) {
        await _reopenOriginal(db, from: from, title: row.title);
      }
      await db.customUpdate(
        'UPDATE tasks SET "order" = "order" - 1 '
        'WHERE plan_date = ? AND "order" > ?',
        variables: [
          Variable.withString(row.planDate),
          Variable.withInt(row.order),
        ],
        updates: {db.tasks},
      );
    });
  }

  /// Puts the carried task titled [title] in the plan of [from] back to
  /// open: the first by order, should the plan hold two alike.
  Future<void> _reopenOriginal(
    AppDatabase db, {
    required String from,
    required String title,
  }) async {
    final original =
        await (db.select(db.tasks)
              ..where(
                (task) =>
                    task.planDate.equals(from) &
                    task.status.equals(TaskStatus.carried.name) &
                    task.title.equals(title),
              )
              ..orderBy([(task) => OrderingTerm(expression: task.order)])
              ..limit(1))
            .getSingleOrNull();
    if (original == null) return;
    await (db.update(db.tasks)..where((task) => task.id.equals(original.id)))
        .write(TasksCompanion(status: Value(TaskStatus.open.name)));
  }

  /// The name of every table, in the order a backup lists them: each
  /// table after the tables it refers to.
  static final List<String> tableNames = [
    for (final table in _tables) table.name,
  ];

  /// Every row of every table, each table in primary-key order.
  Future<TableRows> exportTables() async {
    final db = await _db;
    // One transaction, so the tables agree with each other.
    return await db.transaction(
      () async => {
        for (final table in _tables) table.name: await table.export(db),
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
    final rows = await _staged(tables, version);
    await db.transaction(() async {
      final migrated = await (db.select(
        db.settings,
      )..where((s) => s.key.equals(phase1MigratedKey))).getSingleOrNull();
      // Children first, so no foreign key is left dangling.
      for (final table in _tables.reversed) {
        await table.deleteAll(db);
      }
      await db.batch((batch) {
        for (final table in _tables) {
          table.insertAll(db, batch, rows[table]!);
        }
        if (migrated != null) {
          batch.insert(db.settings, migrated, mode: InsertMode.insertOrIgnore);
        }
      });
    });
  }

  /// Whether a backup written at schema [version] can be restored by this
  /// build: the current version, or an older one it has a loader for.
  bool canRestore(int version) =>
      version == schemaVersion ||
      (version >= 1 && version < schemaVersion && canStageOlderBackup(version));

  /// [tables], written at schema [version], loaded into a scratch database
  /// at that version, upgraded to this build's schema and read back.
  Future<Map<_BackupTable, List<DataClass>>> _staged(
    TableRows tables,
    int version,
  ) async {
    if (!canRestore(version)) {
      throw ArgumentError.value(version, 'version', 'Unreadable schema');
    }
    final setup = version == schemaVersion
        ? null
        : olderBackupSetup(version, tables);
    final staging = AppDatabase(NativeDatabase.memory(setup: setup));
    try {
      if (version == schemaVersion) await _insertRows(staging, tables);
      return {for (final table in _tables) table: await table.all(staging)};
    } on Object catch (error) {
      throw DamagedBackupException(error);
    } finally {
      await staging.close();
    }
  }

  /// Inserts [tables], JSON rows at the current schema, into [db].
  static Future<void> _insertRows(AppDatabase db, TableRows tables) {
    final rows = {
      for (final table in _tables)
        table: table.decode(
          tables[table.name] ?? (throw FormatException('No ${table.name}')),
        ),
    };
    return db.batch((batch) {
      for (final table in _tables) {
        table.insertAll(db, batch, rows[table]!);
      }
    });
  }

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

Task? _taskOf(TaskRow row) {
  final status = TaskStatus.values.asNameMap()[row.status];
  if (status == null) return null;
  return Task(
    id: row.id,
    order: row.order,
    title: row.title,
    estimate: row.estimate,
    status: status,
    carriedFrom: row.carriedFrom,
  );
}

/// A backup's rows could not be read: a field is missing or of the wrong
/// type, a value is out of range, or a link is broken. Nothing changed.
final class DamagedBackupException implements Exception {
  /// Wraps the [cause] the rows were refused for.
  const new(this.cause);

  /// Why the rows were refused.
  final Object cause;

  @override
  String toString() => 'DamagedBackupException: $cause';
}

/// The one list of tables a backup holds, each after the tables it refers
/// to; [DatabaseService.tableNames] reads its names from here.
final List<_BackupTable> _tables = [
  _BackupTable($FacesTable.$name, (db) => db.faces, FaceRow.fromJson),
  _BackupTable($PlansTable.$name, (db) => db.plans, PlanRow.fromJson),
  _BackupTable($TasksTable.$name, (db) => db.tasks, TaskRow.fromJson),
  _BackupTable(
    $SessionsTable.$name,
    (db) => db.sessions,
    SessionRecordRow.fromJson,
  ),
  _BackupTable($SettingsTable.$name, (db) => db.settings, SettingRow.fromJson),
];

/// One table as a backup holds it: its name, and how its rows are read,
/// written and turned to and from JSON.
final class _BackupTable<T extends Table, R extends DataClass> {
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
