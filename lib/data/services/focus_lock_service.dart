import 'package:cubodoro/data/services/service_result.dart';

/// Something that happened to the lock outside the app.
enum FocusLockEvent {
  /// The user left a locked session with the system's unpin gesture
  /// (Android). Never sent for an unlock the app asked for.
  unpinned,

  /// The user took back the permission Focus lock needs, in the system
  /// settings.
  permissionRevoked,
}

/// Blocks other apps while a focus session runs.
///
/// Everything that locks takes a [FocusLockService] by constructor, so
/// tests can swap in a fake. Devices that can't lock use `NoopFocusLock`.
/// Platform errors come back as a [ServiceFailure], never thrown.
abstract interface class FocusLockService {
  /// Whether this device can lock at all. False on an error. Nothing else
  /// here is called on a device that can't.
  Future<bool> isSupported();

  /// Whether the lock pins the app to the screen (Android) rather than
  /// blocking other apps (iOS).
  ///
  /// Pinning can only start with the app in front, and the user confirms it
  /// each time. It hides calls and notifications, has a way out of its own
  /// ([FocusLockEvent.unpinned]) and may lock the phone as it ends.
  bool get pinsApp;

  /// Asks the user for the permission locking needs; the value is whether
  /// they gave it. True at once where none is needed or it was given
  /// before.
  Future<ServiceResult<bool>> requestPermission();

  /// Blocks other apps until [until], replacing any lock in place.
  ///
  /// The platform lifts the lock by [until] without being told, as far as
  /// the system allows, since the app may have been killed by then. A lock
  /// that did not take hold, such as one the user declined, is a
  /// [ServiceFailure].
  Future<ServiceResult<void>> lock({required DateTime until});

  /// Lifts the lock. Succeeds, doing nothing, when there is none, so it is
  /// always safe to call. It may be called while a [lock] is still waiting
  /// for the user's answer, and wins over it.
  Future<ServiceResult<void>> unlock();

  /// What happens to the lock outside the app, from when it is listened
  /// to. A permission revoked while nothing listened, as with the app
  /// closed, is sent on listening.
  Stream<FocusLockEvent> get events;
}
