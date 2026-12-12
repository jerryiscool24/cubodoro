import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:meta/meta.dart';

/// One entry of the session log: a timed session that has ended, and how.
///
/// Not to be confused with the running timer's [Session]: a record is
/// written once, when a session ends, and never changes.
///
/// A record names its face by [slot] only, not by the face's minutes or
/// kind at the time. Whether it was a focus session is read from the face
/// in that slot now (see `SessionRepository`).
@immutable
final class SessionRecord {
  /// Creates a record of a session on [slot] that ran from [startedAt] to
  /// [endedAt], planned for [planned], and ended with [outcome].
  ///
  /// Both instants are kept in UTC, to the whole second (rounded down), as
  /// the log stores them.
  new({
    required this.slot,
    required DateTime startedAt,
    required DateTime endedAt,
    required this.planned,
    required this.outcome,
    this.taskId,
  }) : startedAt = _toSecond(startedAt),
       endedAt = _toSecond(endedAt);

  /// The record of [session] ending at [endedAt] with [outcome].
  factory of(
    Session session, {
    required SessionOutcome outcome,
    required DateTime endedAt,
  }) => SessionRecord(
    slot: session.face.slot,
    startedAt: session.startedAt,
    endedAt: endedAt,
    planned: session.total,
    outcome: outcome,
  );

  /// The cube face the session ran on.
  final FaceSlot slot;

  /// The task the session was for; none until tasks exist.
  final int? taskId;

  /// When the session started (UTC).
  final DateTime startedAt;

  /// When the session ended (UTC).
  final DateTime endedAt;

  /// How long the face was set to run.
  final Duration planned;

  /// How the session ended.
  final SessionOutcome outcome;

  @override
  bool operator ==(Object other) =>
      other is SessionRecord &&
      other.slot == slot &&
      other.taskId == taskId &&
      other.startedAt == startedAt &&
      other.endedAt == endedAt &&
      other.planned == planned &&
      other.outcome == outcome;

  @override
  int get hashCode =>
      Object.hash(slot, taskId, startedAt, endedAt, planned, outcome);

  @override
  String toString() =>
      'SessionRecord($slot, ${outcome.name}, $startedAt to $endedAt, '
      'planned $planned${taskId == null ? '' : ', task $taskId'})';

  /// [time] in UTC, without its fraction of a second.
  static DateTime _toSecond(DateTime time) {
    final utc = time.toUtc();
    return utc.subtract(
      Duration(microseconds: utc.microsecondsSinceEpoch % 1000000),
    );
  }
}
