import 'dart:async';

import 'package:cubodoro/data/services/allow_list_focus_lock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/models/allow_list.dart';

/// A [FocusLockService] for tests: records what was asked of it instead of
/// blocking anything.
base class FakeFocusLock implements FocusLockService {
  /// Creates the lock of a device that can lock if [supported], whose user
  /// gives the permission if [grants].
  new({this.supported = true, this.grants = true});

  /// Whether the device can lock.
  bool supported;

  /// Whether the user gives the permission.
  bool grants;

  /// Whether locking fails.
  bool lockFails = false;

  /// Whether unlocking fails, leaving the lock in place.
  bool unlockFails = false;

  /// When set, [lock] takes hold and answers only once this completes, as
  /// while the user is asked to confirm.
  Completer<void>? lockDialog;

  /// How many times permission was asked for.
  int permissionRequests = 0;

  /// The end time of every lock asked for, in order.
  final locks = <DateTime>[];

  /// How many times unlocking was asked for.
  int unlocks = 0;

  /// When the lock in place ends, or null when nothing is locked.
  DateTime? lockedUntil;

  final _events = StreamController<FocusLockEvent>.broadcast(sync: true);

  /// Whether anything was asked of the platform beyond [isSupported].
  bool get wasUsed => permissionRequests > 0 || locks.isNotEmpty || unlocks > 0;

  /// Has the platform report [event], which also ends the lock.
  void report(FocusLockEvent event) {
    lockedUntil = null;
    _events.add(event);
  }

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<ServiceResult<bool>> requestPermission() async {
    permissionRequests++;
    return ServiceSuccess(grants);
  }

  @override
  Future<ServiceResult<void>> lock({required DateTime until}) async {
    locks.add(until);
    if (lockDialog case final dialog?) await dialog.future;
    if (lockFails) return const ServiceFailure('lock failed');
    lockedUntil = until;
    return const ServiceSuccess(null);
  }

  @override
  Future<ServiceResult<void>> unlock() async {
    unlocks++;
    if (unlockFails) return const ServiceFailure('unlock failed');
    lockedUntil = null;
    return const ServiceSuccess(null);
  }

  @override
  Stream<FocusLockEvent> get events => _events.stream;
}

/// A [FakeFocusLock] that lets an allow list through, as on iOS (#64).
final class FakeAllowListFocusLock extends FakeFocusLock
    implements AllowListFocusLock {
  /// Creates the lock of a device that can lock if [supported], whose user
  /// gives the permission if [grants].
  new({super.supported, super.grants});

  /// What the user picks; null if they cancel.
  AllowList? picks = const AllowList(selection: 'picked', count: 3);

  /// Whether the picker fails to open.
  bool pickerFails = false;

  /// Whether the device can't read the list it is given.
  bool listUnreadable = false;

  /// The list each opened picker started from, in order.
  final pickerStarts = <AllowList?>[];

  /// The apps let through the next lock.
  AllowList? allowed;

  /// The apps let through each lock asked for, in order.
  final allowedInLocks = <AllowList?>[];

  @override
  Future<ServiceResult<AllowList?>> pickAllowedApps(AllowList? current) async {
    pickerStarts.add(current);
    if (pickerFails) return const ServiceFailure('picker failed');
    return ServiceSuccess(picks);
  }

  @override
  Future<ServiceResult<void>> allowApps(AllowList? list) async {
    if (listUnreadable && list != null) {
      return const ServiceFailure('unreadable');
    }
    allowed = list;
    return const ServiceSuccess(null);
  }

  @override
  Future<ServiceResult<void>> lock({required DateTime until}) {
    allowedInLocks.add(allowed);
    return super.lock(until: until);
  }
}
