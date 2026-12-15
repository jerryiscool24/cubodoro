import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/allow_list_focus_lock.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:flutter/foundation.dart';

/// Why the last pick of allowed apps changed nothing.
enum AllowListProblem {
  /// The user picked more than [AllowList.maxApps] apps.
  tooManyApps,

  /// The system's app picker failed to open.
  pickerFailed,
}

/// The apps Focus lock lets through (#64): what the user picked, what is
/// stored and what the platform was told. Owned by `FocusLockSetting`,
/// which only has one where the platform blocks app by app (iOS).
class AllowListSetting extends ChangeNotifier {
  /// Creates the setting; nothing is let through until [load].
  new({required this._settings, required this._service});

  final SettingsRepository _settings;
  final AllowListFocusLock _service;
  AllowList? _apps;
  AllowList? _tooLong;
  AllowListProblem? _problem;
  bool _isPicking = false;
  bool _disposed = false;

  /// The apps let through, or null until the user has picked: an empty
  /// list is a choice too.
  AllowList? get apps => _apps;

  /// Why the last [pick] changed nothing, unless it was cancelled.
  AllowListProblem? get problem => _problem;

  /// Reads the stored list and lets its apps through. A list this device
  /// can't read is forgotten.
  Future<void> load() async {
    final stored = await _settings.loadAllowList();
    final applied = await _service.allowApps(stored);
    if (stored != null && !applied.isSuccess) return await forget();
    _set(stored);
  }

  /// Opens the system's app picker, then stores the picked apps and lets
  /// them through. Completes with whether it did.
  ///
  /// Too many apps are not taken, but the next pick starts from them, so
  /// the user can take some out.
  Future<bool> pick() async {
    if (_isPicking) return false;
    _isPicking = true;
    final result = await _service.pickAllowedApps(_tooLong ?? _apps);
    _isPicking = false;
    return switch (result) {
      ServiceFailure() => _refuse(AllowListProblem.pickerFailed),
      ServiceSuccess(value: null) => _refuse(null),
      ServiceSuccess(value: final picked?) when picked.isTooLong => _refuse(
        AllowListProblem.tooManyApps,
        tooLong: picked,
      ),
      ServiceSuccess(value: final picked?) => await _take(picked),
    };
  }

  /// Lets nothing through any more and forgets the list.
  Future<void> forget() async {
    _set(null);
    await _service.allowApps(null);
    await _settings.saveAllowList(null);
  }

  /// Forgets a [problem], as when the user leaves the screen that said it.
  void clearProblem() => _refuse(null);

  Future<bool> _take(AllowList picked) async {
    final applied = await _service.allowApps(picked);
    if (!applied.isSuccess) return _refuse(AllowListProblem.pickerFailed);
    await _settings.saveAllowList(picked);
    _set(picked);
    return true;
  }

  bool _refuse(AllowListProblem? problem, {AllowList? tooLong}) {
    _problem = problem;
    _tooLong = tooLong;
    _notify();
    return false;
  }

  void _set(AllowList? apps) {
    _apps = apps;
    _problem = null;
    _tooLong = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
