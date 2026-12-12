import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:meta/meta.dart';

/// Where the timer is: every state is a case of this sealed class, so a
/// `switch` over it must handle each one.
///
/// [TimerIdle] → [TimerArming] → [TimerRunning] ⇄ [TimerPaused], and a
/// running session reaching its end becomes [TimerFinished]. Time is never
/// counted here: a state holds timestamps, and the caller asks it about a
/// moment read from the `Clock`.
@immutable
sealed class TimerState {
  const new();

  /// The face this state is about, or null when idle.
  Face? get face;
}

/// Nothing is armed or timed.
final class TimerIdle extends TimerState {
  /// Creates the idle state.
  const new();

  @override
  Face? get face => null;

  @override
  bool operator ==(Object other) => other is TimerIdle;

  @override
  int get hashCode => (TimerIdle).hashCode;

  @override
  String toString() => 'TimerIdle()';
}

/// The cube has landed on [face]; its session starts once the arm has run
/// for [duration] from [since], unless the cube flips away first.
final class TimerArming extends TimerState {
  /// Creates an arm of [face] that began at [since].
  const new({required this.face, required this.since});

  /// How long the arm lasts before the session starts.
  static const Duration duration = Duration(milliseconds: 1500);

  @override
  final Face face;

  /// When the arm began: when the cube landed on [face].
  final DateTime since;

  /// When the arm completes and the session starts.
  DateTime get completesAt => since.add(duration);

  /// How far the arm has got at [now], from 0 (just landed) to 1 (complete).
  double progressAt(DateTime now) =>
      (now.difference(since).inMicroseconds / duration.inMicroseconds).clamp(
        0.0,
        1.0,
      );

  /// Whether the arm has run its full [duration] by [now].
  bool isCompleteAt(DateTime now) => !now.isBefore(completesAt);

  /// The session this arm starts, beginning the moment the arm completes,
  /// so a late check does not shorten it.
  Session start() => Session.start(face, at: completesAt);

  @override
  bool operator ==(Object other) =>
      other is TimerArming && other.face == face && other.since == since;

  @override
  int get hashCode => Object.hash(face, since);

  @override
  String toString() => 'TimerArming(${face.slot}, since $since)';
}

/// [session] is counting down.
final class TimerRunning extends TimerState {
  /// Creates the running state for [session].
  const new(this.session);

  /// The session counting down.
  final Session session;

  @override
  Face get face => session.face;

  @override
  bool operator ==(Object other) =>
      other is TimerRunning && other.session == session;

  @override
  int get hashCode => Object.hash(TimerRunning, session);

  @override
  String toString() => 'TimerRunning($session)';
}

/// [session] is paused, holding the time it had left.
final class TimerPaused extends TimerState {
  /// Creates the paused state for [session].
  const new(this.session);

  /// The paused session.
  final Session session;

  @override
  Face get face => session.face;

  @override
  bool operator ==(Object other) =>
      other is TimerPaused && other.session == session;

  @override
  int get hashCode => Object.hash(TimerPaused, session);

  @override
  String toString() => 'TimerPaused($session)';
}

/// [session] ran to its end.
final class TimerFinished extends TimerState {
  /// Creates the finished state for [session].
  const new(this.session);

  /// The session that ran out.
  final Session session;

  @override
  Face get face => session.face;

  @override
  bool operator ==(Object other) =>
      other is TimerFinished && other.session == session;

  @override
  int get hashCode => Object.hash(TimerFinished, session);

  @override
  String toString() => 'TimerFinished($session)';
}
