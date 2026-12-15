import 'dart:async';

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/allow_list_focus_lock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/ui/settings/view_models/allow_list_setting.dart';
import 'package:flutter/foundation.dart';

/// Whether Focus lock is on (#62): the Settings toggle, its permission and
/// what is stored. Owned by `LockedFocus`.
///
/// Off until the user turns it on and gives the permission. It goes off by
/// itself when the permission is revoked in the system settings.
///
/// Where the platform blocks app by app, it is never on before the user had
/// the chance to pick the apps that stay open ([allowList]).
class FocusLockSetting extends ChangeNotifier {
  /// Reads the stored setting from [_settings] and asks [_service] whether
  /// the device can lock, at once.
  new({required this._settings, required this._service}) {
    loaded = _load();
  }

  final SettingsRepository _settings;
  final FocusLockService _service;
  StreamSubscription<FocusLockEvent>? _events;

  /// The apps let through; null where the platform doesn't block app by
  /// app.
  late final AllowListSetting? allowList = switch (_service) {
    final AllowListFocusLock service => AllowListSetting(
      settings: _settings,
      service: service,
    ),
    _ => null,
  };

  /// Whether the lock pins the app to the screen, with the limits that has
  /// ([FocusLockService.pinsApp]).
  bool get pinsApp => _service.pinsApp;

  bool _isSupported = false;
  bool _isOn = false;
  bool _wasRefused = false;
  bool _disposed = false;

  /// Completes once the stored setting and the device's support are known.
  late final Future<void> loaded;

  /// Whether the device can lock; the setting is hidden until it can.
  bool get isSupported => _isSupported;

  /// Whether other apps are blocked while a focus face runs.
  bool get isOn => _isSupported && _isOn;

  /// Whether the user refused the permission the last time [turnOn] asked.
  bool get wasRefused => _wasRefused;

  /// Asks for the permission and, if given, turns Focus lock on and stores
  /// it. Completes with whether it is on.
  ///
  /// With an [allowList], the user picks it in between, or confirms the one
  /// stored: the system voids it if the permission was taken back, which
  /// can't always be told. Without a pick it stays off.
  Future<bool> turnOn() async {
    final asked = await _service.requestPermission();
    if (_disposed) return false;
    final granted = asked is ServiceSuccess<bool> && asked.value;
    _wasRefused = !granted;
    final ready = granted && (await allowList?.pick() ?? true);
    if (_disposed) return false;
    _isOn = ready;
    notifyListeners();
    if (_isOn) await _settings.saveFocusLock(true);
    return isOn;
  }

  /// Turns Focus lock off at once, and stores it.
  Future<void> turnOff() async {
    _set(false);
    await _settings.saveFocusLock(false);
  }

  /// Forgets a refusal, as when the explanation opens again.
  void clearRefusal() {
    _wasRefused = false;
    allowList?.clearProblem();
  }

  /// Loads the stored setting again, after an import or a delete replaced
  /// it.
  ///
  /// An import may turn Focus lock off but never on: the backup may be
  /// from another device, and this one never asked its user.
  Future<void> reload() async {
    await loaded;
    if (_isSupported) await allowList?.load();
    final on = await _settings.loadFocusLock();
    if (_disposed) return;
    if (on && !_isOn) {
      await _settings.saveFocusLock(false);
    } else {
      _set(on);
    }
  }

  Future<void> _load() async {
    final on = await _settings.loadFocusLock();
    final supported = await _service.isSupported();
    // Before it reads as on, so no lock comes before its allow list.
    if (supported) await allowList?.load();
    if (_disposed) return;
    _isSupported = supported;
    final list = allowList;
    if (supported && on && list != null && list.apps == null) {
      await turnOff();
    } else {
      _set(on);
    }
    if (supported && !_disposed) _events = _service.events.listen(_onEvent);
  }

  void _onEvent(FocusLockEvent event) {
    if (event != FocusLockEvent.permissionRevoked) return;
    if (_isOn) unawaited(turnOff());
    // The system voids the picked apps with the permission.
    unawaited(allowList?.forget());
  }

  void _set(bool on) {
    _isOn = on;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_events?.cancel());
    allowList?.dispose();
    super.dispose();
  }
}
