import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/service_result.dart';

/// The [FocusLockService] of a device that can't lock: not supported, so
/// the setting is hidden, and it never locks.
final class NoopFocusLock implements FocusLockService {
  /// The one such service there is.
  const new();

  @override
  Future<bool> isSupported() async => false;

  @override
  bool get pinsApp => false;

  @override
  Future<ServiceResult<bool>> requestPermission() async =>
      const ServiceSuccess(false);

  @override
  Future<ServiceResult<void>> lock({required DateTime until}) async =>
      const ServiceFailure('Focus lock is not supported');

  @override
  Future<ServiceResult<void>> unlock() async => const ServiceSuccess(null);

  @override
  Stream<FocusLockEvent> get events => const Stream.empty();
}
