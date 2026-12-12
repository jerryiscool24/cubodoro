import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:meta/meta.dart';

/// One entry of the session log: a timed session that has ended, and how.
///
/// Not to be confused with the running timer's [Session]: a record is
/// written once, when a session ends, and never changes.
///
/// A record keeps the [kind] its face had when the session ended, so
/// editing the face later never changes whether a past session was a focus
/// round.
@immutable
final class SessionRecord {
  /// Creates a record of a [kind] session on [slot] that ran from
  /// [startedAt] to [endedAt], planned for [planned], and ended with
  /// [outcome].
  ///
  /// Both instants are kept in UTC, to the whole second (rounded down), as
  /// the log stores them.
  new({
    required this.slot,
    required this.kind,
    required DateTime startedAt,
    required DateTime endedAt,
    required this.planned,
    required this.outcome,
    this.taskId,
  }) : startedAt = _toSecond(startedAt),
       endedAt = _toSecond(endedAt);

  /// The record of [session] ending at [endedAt] with [outcome], for the
  /// task [taskId] if any.
  factory of(
    Session session, {
    required SessionOutcome outcome,
    required DateTime endedAt,
    int? taskId,
  }) => SessionRecord(
    slot: session.face.slot,
    kind: session.face.kind,
    startedAt: session.startedAt,
    endedAt: endedAt,
    planned: session.total,
    outcome: outcome,
    taskId: taskId,
  );

  /// The cube face the session ran on.
  final FaceSlot slot;

  /// Whether the session was focus or a break, as its face was set when
  /// the session ended.
  final FaceKind kind;

  /// The task a completed focus session was for: the plan's current task
  /// when it ended. Null for breaks, stopped sessions and unplanned days.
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
      other.kind == kind &&
      other.taskId == taskId &&
      other.startedAt == startedAt &&
      other.endedAt == endedAt &&
      other.planned == planned &&
      other.outcome == outcome;

  @override
  int get hashCode =>
      Object.hash(slot, kind, taskId, startedAt, endedAt, planned, outcome);

  @override
  String toString() =>
      'SessionRecord($slot, ${kind.name}, ${outcome.name}, '
      '$startedAt to $endedAt, planned $planned'
      '${taskId == null ? '' : ', task $taskId'})';

  /// [time] in UTC, without its fraction of a second.
  static DateTime _toSecond(DateTime time) {
    final utc = time.toUtc();
    return utc.subtract(
      Duration(microseconds: utc.microsecondsSinceEpoch % 1000000),
    );
  }
}
