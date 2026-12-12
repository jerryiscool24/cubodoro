import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:flutter/foundation.dart';

/// The single source of truth for the session log: every timed session
/// that ended, and from it how many focus rounds were completed today.
///
/// A round is a [SessionOutcome.completed] record on a face that is a focus
/// face now, ending on the [Clock]'s local date, so the count starts again
/// at local midnight. Records name their face by slot only, so changing a
/// face's kind changes which of its past sessions count as rounds.
class SessionRepository {
  /// Creates the repository over the app's [_database], reading "today"
  /// from [_clock].
  const new({required this._database, required this._clock});

  final DatabaseService _database;
  final Clock _clock;

  /// Adds [record] to the log.
  ///
  /// A storage failure is logged and dropped rather than thrown: losing
  /// one record must never break the cube.
  Future<void> record(SessionRecord record) async {
    try {
      await _database.addSessionRecord(record);
    } on Object catch (error) {
      debugPrint('SessionRepository: could not record $record ($error)');
    }
  }

  /// Every record that ended on [day]'s local calendar date, in the order
  /// they ended.
  Future<List<SessionRecord>> recordsOn(DateTime day) {
    final (:from, :to) = _localDate(day);
    return _database.sessionRecordsEnded(from: from, to: to);
  }

  /// The focus rounds completed today, by the [Clock].
  ///
  /// An unreadable database reads as 0 rather than failing the cube.
  Future<int> completedFocusRoundsToday() async {
    try {
      final (:from, :to) = _localDate(_clock.now());
      final edited = Face.bySlot(await _database.faces());
      return await _database.countSessionRecords(
        slots: [
          for (final face in Face.defaults)
            if ((edited[face.slot] ?? face).kind == FaceKind.focus) face.slot,
        ],
        outcome: SessionOutcome.completed,
        from: from,
        to: to,
      );
    } on Object catch (error) {
      debugPrint('SessionRepository: reading no rounds ($error)');
      return 0;
    }
  }

  /// The instants [time]'s local calendar date starts and ends at.
  static ({DateTime from, DateTime to}) _localDate(DateTime time) {
    final local = time.toLocal();
    return (
      from: DateTime(local.year, local.month, local.day),
      to: DateTime(local.year, local.month, local.day + 1),
    );
  }
}
