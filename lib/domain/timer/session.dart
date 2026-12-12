import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session_end.dart';
import 'package:meta/meta.dart';

/// One timed run of a duration face, pinned to wall-clock timestamps.
///
/// A session never counts: how much time is left is always worked out from
/// [endsAt] and the current time, so it stays exact however long the app
/// sleeps. While paused, [pausedRemaining] holds the time that was left.
@immutable
final class Session {
  /// Creates a session on [face] that started at [startedAt] and ends at
  /// [endsAt], paused with [pausedRemaining] left if that is given.
  const new({
    required this.face,
    required this.startedAt,
    required this.endsAt,
    this.pausedRemaining,
  });

  /// A session on [face] starting [at] the given time and running for the
  /// face's full length.
  factory start(Face face, {required DateTime at}) =>
      Session(face: face, startedAt: at, endsAt: at.add(face.duration));

  /// The face being timed.
  final Face face;

  /// When the session started.
  final DateTime startedAt;

  /// When the session ends if it keeps running.
  final DateTime endsAt;

  /// The time left when the session was paused, or null while it runs.
  final Duration? pausedRemaining;

  /// The session's full length: the face's duration.
  Duration get total => face.duration;

  /// How the session ends: what its end means for the user.
  SessionEnd get end => SessionEnd.of(face.kind);

  /// Whether the session is paused.
  bool get isPaused => pausedRemaining != null;

  /// The time left at [now]: [pausedRemaining] while paused, otherwise the
  /// time until [endsAt], never below zero.
  Duration remainingAt(DateTime now) {
    final paused = pausedRemaining;
    if (paused != null) return paused;
    final left = endsAt.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// How much of the session is left at [now], from 1 (all of it) to 0.
  double fractionLeftAt(DateTime now) =>
      remainingAt(now).inMicroseconds / total.inMicroseconds;

  /// A copy of this session with the given fields replaced.
  Session copyWith({
    Face? face,
    DateTime? startedAt,
    DateTime? endsAt,
    Duration? pausedRemaining,
  }) => Session(
    face: face ?? this.face,
    startedAt: startedAt ?? this.startedAt,
    endsAt: endsAt ?? this.endsAt,
    pausedRemaining: pausedRemaining ?? this.pausedRemaining,
  );

  /// This session paused at [now], holding the time it had left then.
  Session pauseAt(DateTime now) => copyWith(pausedRemaining: remainingAt(now));

  /// This session resumed at [now]: it ends once the time it held while
  /// paused has run from [now].
  Session resumeAt(DateTime now) => Session(
    face: face,
    startedAt: startedAt,
    endsAt: now.add(remainingAt(now)),
  );

  /// Whether a running session has reached [endsAt] by [now]. A paused
  /// session is never over.
  bool isOverAt(DateTime now) => !isPaused && !now.isBefore(endsAt);

  @override
  bool operator ==(Object other) =>
      other is Session &&
      other.face == face &&
      other.startedAt == startedAt &&
      other.endsAt == endsAt &&
      other.pausedRemaining == pausedRemaining;

  @override
  int get hashCode => Object.hash(face, startedAt, endsAt, pausedRemaining);

  @override
  String toString() =>
      'Session(${face.slot}, $startedAt to $endsAt'
      '${isPaused ? ', paused with $pausedRemaining left' : ''})';
}
