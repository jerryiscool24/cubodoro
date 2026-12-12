import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/data/database/phase1_migration.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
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

  /// How many session records on one of [slots] ended with [outcome] from
  /// [from] up to but not including [to].
  Future<int> countSessionRecords({
    required Iterable<FaceSlot> slots,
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
            db.sessions.faceId.isIn([for (final slot in slots) slot.index]),
      );
    return await query.map((row) => row.read(count)).getSingle() ?? 0;
  }

  /// Every row of every table, each table in primary-key order.
  Future<TableRows> exportTables() async {
    final db = await _db;
    Future<List<Map<String, Object?>>> rows<T extends HasResultSet>(
      SimpleSelectStatement<T, DataClass> query,
    ) async => [
      for (final row in await query.get())
        row.toJson(serializer: _backupSerializer),
    ];

    // One transaction, so the tables agree with each other.
    return await db.transaction(
      () async => {
        'faces': await rows(
          db.select(db.faces)..orderBy([(t) => OrderingTerm(expression: t.id)]),
        ),
        'plans': await rows(
          db.select(db.plans)
            ..orderBy([(t) => OrderingTerm(expression: t.date)]),
        ),
        'tasks': await rows(
          db.select(db.tasks)..orderBy([(t) => OrderingTerm(expression: t.id)]),
        ),
        'sessions': await rows(
          db.select(db.sessions)
            ..orderBy([(t) => OrderingTerm(expression: t.id)]),
        ),
        'settings': await rows(
          db.select(db.settings)
            ..orderBy([(t) => OrderingTerm(expression: t.key)]),
        ),
      },
    );
  }

  /// Closes the database. Nothing can be read or written afterwards.
  Future<void> close() async {
    _closed = true;
    await _database.close();
  }
}

FacesCompanion _rowOf(Face face) => FacesCompanion.insert(
  position: face.slot.index,
  kind: switch (face.kind) {
    FaceKind.focus => 'focus',
    FaceKind.breakTime => 'break',
  },
  minutes: face.minutes,
  label: face.label,
  ringColor: face.ringColor,
);

Face? _faceOf(FaceRow row) {
  final kind = switch (row.kind) {
    'focus' => FaceKind.focus,
    'break' => FaceKind.breakTime,
    _ => null,
  };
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

/// `sessions.faceId` holds the face's slot index (its `faces.position`),
/// not a `faces.id`: a face has a row only once edited, but every session
/// runs on a slot. So the column has no foreign key, and 0 (the Clock
/// face) never appears.
SessionsCompanion _sessionRowOf(SessionRecord record) =>
    SessionsCompanion.insert(
      faceId: record.slot.index,
      taskId: Value(record.taskId),
      startedAt: record.startedAt,
      endedAt: record.endedAt,
      plannedSeconds: record.planned.inSeconds,
      outcome: record.outcome,
    );

SessionRecord? _sessionRecordOf(SessionRecordRow row) {
  if (row.faceId < 0 || row.faceId >= FaceSlot.values.length) return null;
  return SessionRecord(
    slot: FaceSlot.values[row.faceId],
    taskId: row.taskId,
    startedAt: row.startedAt,
    endedAt: row.endedAt,
    planned: Duration(seconds: row.plannedSeconds),
    outcome: row.outcome,
  );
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
