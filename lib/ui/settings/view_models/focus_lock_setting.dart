import 'dart:async';

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:flutter/foundation.dart';

/// Whether Focus lock is on (#62): the Settings toggle, its permission and
/// what is stored. Owned by `LockedFocus`.
///
/// Off until the user turns it on and gives the permission. It goes off by
/// itself when the permission is revoked in the system settings.
class FocusLockSetting extends ChangeNotifier {
  /// Reads the stored setting from [_settings] and asks [_service] whether
  /// the device can lock, at once.
  new({required this._settings, required this._service}) {
    loaded = _load();
  }

  final SettingsRepository _settings;
  final FocusLockService _service;
  StreamSubscription<FocusLockEvent>? _events;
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
  Future<bool> turnOn() async {
    final asked = await _service.requestPermission();
    if (_disposed) return false;
    _isOn = asked is ServiceSuccess<bool> && asked.value;
    _wasRefused = !_isOn;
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
  void clearRefusal() => _wasRefused = false;

  /// Loads the stored setting again, after an import or a delete replaced
  /// it.
  ///
  /// An import may turn Focus lock off but never on: the backup may be
  /// from another device, and this one never asked its user.
  Future<void> reload() async {
    await loaded;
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
    if (_disposed) return;
    _isSupported = supported;
    _set(on);
    if (supported) _events = _service.events.listen(_onEvent);
  }

  void _onEvent(FocusLockEvent event) {
    if (event == FocusLockEvent.permissionRevoked && _isOn) {
      unawaited(turnOff());
    }
  }

  void _set(bool on) {
    _isOn = on;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_events?.cancel());
    super.dispose();
  }
}
