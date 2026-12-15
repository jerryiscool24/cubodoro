import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/ui/settings/view_models/focus_lock_setting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The Focus lock setting (#62): off until the user turns it on and gives
/// the permission.
void main() {
  late SettingsRepository settings;
  late FakeFocusLock lock;

  setUp(() {
    settings = SettingsRepository(database: deviceDatabase(memoryPrefs()));
    lock = FakeFocusLock();
  });

  /// The setting as the app opens with what is stored, once loaded.
  Future<FocusLockSetting> open() async {
    final setting = FocusLockSetting(settings: settings, service: lock);
    addTearDown(setting.dispose);
    await setting.loaded;
    return setting;
  }

  test('is off on a fresh install, asking for nothing', () async {
    final setting = await open();

    expect(setting.isSupported, isTrue);
    expect(setting.isOn, isFalse);
    expect(lock.wasUsed, isFalse);
  });

  test('turning it on asks permission, and stays on after a restart', () async {
    final setting = await open();

    expect(await setting.turnOn(), isTrue);

    expect(lock.permissionRequests, 1);
    expect(setting.isOn, isTrue);
    expect((await open()).isOn, isTrue);
  });

  test('a refusal leaves it off', () async {
    lock.grants = false;
    final setting = await open();

    expect(await setting.turnOn(), isFalse);

    expect(setting.isOn, isFalse);
    expect(setting.wasRefused, isTrue);
    expect((await open()).isOn, isFalse);
  });

  test('a revoked permission turns it off for good', () async {
    final setting = await open();
    await setting.turnOn();

    lock.report(FocusLockEvent.permissionRevoked);
    await pumpEventQueue();

    expect(setting.isOn, isFalse);
    expect((await open()).isOn, isFalse);
  });

  test('is off on a device that can no longer lock', () async {
    await settings.saveFocusLock(true);
    lock.supported = false;

    final setting = await open();

    expect(setting.isSupported, isFalse);
    expect(setting.isOn, isFalse);
  });

  test('an import never turns it on, as no permission was asked', () async {
    final setting = await open();
    await settings.saveFocusLock(true);

    await setting.reload();

    expect(setting.isOn, isFalse);
    expect((await open()).isOn, isFalse);
  });

  test('an import turns it off, or leaves it on', () async {
    final setting = await open();
    await setting.turnOn();

    await setting.reload();
    expect(setting.isOn, isTrue);

    await settings.saveFocusLock(false);
    await setting.reload();
    expect(setting.isOn, isFalse);
  });
}
