import 'package:cubodoro/domain/timer/session.dart';
import 'package:meta/meta.dart';

/// Something that happened which Focus lock has a rule about: what
/// `LockRules` is told.
@immutable
sealed class LockChange {
  const new();
}

/// The face in front landed.
final class FaceLanded extends LockChange {
  /// Creates the landing.
  const new();
}

/// The platform answered whether the lock of [session] took hold.
final class LockAnswered extends LockChange {
  /// Creates the answer about [session].
  const new(this.session, {required this.holds});

  /// The session the lock was for.
  final Session session;

  /// Whether the lock took hold.
  final bool holds;
}

/// The user left the lock with the system's unpin gesture.
final class Unpinned extends LockChange {
  /// Creates the unpinning.
  const new();
}

/// Focus lock was turned on.
final class LockTurnedOn extends LockChange {
  /// Creates the change.
  const new();
}

/// Focus lock was turned off, by the user or with its permission.
final class LockTurnedOff extends LockChange {
  /// Creates the change.
  const new();
}
