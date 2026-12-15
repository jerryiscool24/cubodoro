import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/models/allow_list.dart';

/// A [FocusLockService] that blocks every app but the ones the user picked
/// (iOS), rather than pinning the app to the screen (Android).
abstract interface class AllowListFocusLock implements FocusLockService {
  /// Opens the system's app picker on [current] (none picked if null) and
  /// completes with what the user picked, or null if they cancelled.
  ///
  /// Needs the permission. It changes nothing by itself: pass the list to
  /// [allowApps].
  Future<ServiceResult<AllowList?>> pickAllowedApps(AllowList? current);

  /// Lets the apps in [list] (none if null) through every later lock.
  ///
  /// The platform forgets it with the app, so it is called on each launch
  /// before the first lock. A [list] the platform can't read, as after a
  /// move to a new phone, is a [ServiceFailure].
  Future<ServiceResult<void>> allowApps(AllowList? list);
}
