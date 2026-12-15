import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:drift/drift.dart';

/// The session log in the app's database: `DatabaseService.sessions`.
///
/// Repositories are its only callers, through `DatabaseService`.
class SessionQueries {
  /// Queries the database [_db] gives once it is ready.
  const new(this._db);

  final Future<AppDatabase> Function() _db;

  /// Adds [record] to the session log.
  Future<void> add(SessionRecord record) async {
    final db = await _db();
    await db.into(db.sessions).insert(_rowOf(record));
  }

  /// The session records that ended from [from] up to but not including
  /// [to], in the order they ended.
  Future<List<SessionRecord>> ended({
    required DateTime from,
    required DateTime to,
  }) async {
    final db = await _db();
    final rows =
        await (db.select(db.sessions)
              ..where((session) => _endedWithin(session, from, to))
              ..orderBy([
                (session) => OrderingTerm(expression: session.endedAt),
                (session) => OrderingTerm(expression: session.id),
              ]))
            .get();
    return [for (final row in rows) ?_recordOf(row)];
  }

  /// How many [kind] session records ended with [outcome] from [from] up to
  /// but not including [to].
  Future<int> count({
    required FaceKind kind,
    required SessionOutcome outcome,
    required DateTime from,
    required DateTime to,
  }) async {
    final db = await _db();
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
SessionsCompanion _rowOf(SessionRecord record) => SessionsCompanion.insert(
  faceId: record.slot.index,
  kind: faceKindNames[record.kind]!,
  taskId: Value(record.taskId),
  startedAt: record.startedAt,
  endedAt: record.endedAt,
  plannedSeconds: record.planned.inSeconds,
  outcome: record.outcome,
);

SessionRecord? _recordOf(SessionRecordRow row) {
  final kind = faceKindNamed(row.kind);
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
