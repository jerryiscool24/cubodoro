import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:cubodoro/ui/settings/view_models/allow_list_setting.dart';
import 'package:cubodoro/ui/settings/view_models/focus_lock_setting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The apps Focus lock lets through on iOS (#64), as part of its setting.
void main() {
  const three = AllowList(selection: 'picked', count: 3);
  const fifty = AllowList(selection: 'fifty', count: 50);
  const tooMany = AllowList(selection: 'too many', count: 51);
  late SettingsRepository settings;
  late FakeAllowListFocusLock lock;

  setUp(() {
    settings = SettingsRepository(database: deviceDatabase(memoryPrefs()));
    lock = FakeAllowListFocusLock();
  });

  /// The setting as the app opens with what is stored, once loaded.
  Future<FocusLockSetting> open() async {
    final setting = FocusLockSetting(settings: settings, service: lock);
    addTearDown(setting.dispose);
    await setting.loaded;
    return setting;
  }

  /// The setting on, with [three] allowed.
  Future<FocusLockSetting> openOn() async {
    final setting = await open();
    expect(await setting.turnOn(), isTrue);
    return setting;
  }

  /// The allow list of [setting], which has one as its lock takes one.
  AllowListSetting listOf(FocusLockSetting setting) {
    // Safe: `lock` is an AllowListFocusLock, so the setting made a list.
    return setting.allowList!;
  }

  test('there is none on a platform that does not let apps through', () async {
    final setting = FocusLockSetting(
      settings: settings,
      service: FakeFocusLock(),
    );
    addTearDown(setting.dispose);

    expect(setting.allowList, isNull);
  });

  test('turning Focus lock on the first time opens the picker once the '
      'permission is given, then lets the picked apps through', () async {
    final setting = await openOn();

    expect(lock.pickerStarts, [null]);
    expect(listOf(setting).apps, three);
    expect(lock.allowed, three);
  });

  test('a refused permission never opens the picker', () async {
    lock.grants = false;

    await (await open()).turnOn();

    expect(lock.pickerStarts, isEmpty);
  });

  test('picking no apps is a choice too, and turns it on', () async {
    lock.picks = const AllowList(selection: 'none', count: 0);

    final setting = await openOn();

    expect(listOf(setting).apps?.count, 0);
  });

  test(
    'cancelling the first pick leaves Focus lock off, not refused',
    () async {
      lock.picks = null;
      final setting = await open();

      expect(await setting.turnOn(), isFalse);

      expect(setting.isOn, isFalse);
      expect(setting.wasRefused, isFalse);
      expect(listOf(setting).problem, isNull);
      expect((await open()).isOn, isFalse);
    },
  );

  test('a picker that fails to open says so and leaves Focus lock '
      'off', () async {
    lock.pickerFails = true;
    final setting = await open();

    expect(await setting.turnOn(), isFalse);

    expect(listOf(setting).problem, AllowListProblem.pickerFailed);
  });

  test('turning it on again opens the picker on the list, as a permission '
      'taken back meanwhile would have voided it', () async {
    final setting = await openOn();
    await setting.turnOff();

    lock.picks = fifty;
    expect(await setting.turnOn(), isTrue);

    expect(lock.pickerStarts, [null, three]);
    expect(listOf(setting).apps, fifty);
  });

  test('a restart lets the stored apps through before Focus lock reads as '
      'on', () async {
    await openOn();
    lock.allowed = null;
    AllowList? allowedWhenOn;
    final setting = FocusLockSetting(settings: settings, service: lock);
    addTearDown(setting.dispose);
    setting.addListener(() {
      if (setting.isOn) allowedWhenOn ??= lock.allowed;
    });

    await setting.loaded;

    expect(allowedWhenOn, three);
    expect(listOf(setting).apps, three);
  });

  test('changing the list starts from it, and a cancel keeps it', () async {
    final setting = await openOn();
    lock.picks = fifty;

    await listOf(setting).pick();
    expect(lock.pickerStarts.last, three);
    expect(lock.allowed, fifty);
    expect(listOf(await open()).apps, fifty);

    lock.picks = null;
    await listOf(setting).pick();
    expect(listOf(setting).apps, fifty);
    expect(lock.allowed, fifty);
  });

  test('more than 50 apps are not taken: it says so, keeps the list and '
      'starts the next pick from them', () async {
    final setting = await openOn();
    final allowList = listOf(setting);
    lock.picks = tooMany;

    await allowList.pick();
    expect(allowList.problem, AllowListProblem.tooManyApps);
    expect(allowList.apps, three);
    expect(lock.allowed, three);

    lock.picks = fifty;
    await allowList.pick();
    expect(lock.pickerStarts.last, tooMany);
    expect(allowList.problem, isNull);
    expect(allowList.apps, fifty);
  });

  test('a revoked permission forgets the list, as the system voids '
      'it', () async {
    final setting = await openOn();

    lock.report(FocusLockEvent.permissionRevoked);
    await pumpEventQueue();

    expect(setting.isOn, isFalse);
    expect(listOf(setting).apps, isNull);
    expect(lock.allowed, isNull);
    expect(listOf(await open()).apps, isNull);
  });

  test('a permission revoked while Focus lock is off forgets the list '
      'too', () async {
    final setting = await openOn();
    await setting.turnOff();

    lock.report(FocusLockEvent.permissionRevoked);
    await pumpEventQueue();

    expect(listOf(setting).apps, isNull);
  });

  test('a stored list this phone cannot read is forgotten and turns Focus '
      'lock off, so the user picks again', () async {
    await openOn();
    lock.listUnreadable = true;

    final setting = await open();

    expect(setting.isOn, isFalse);
    expect(listOf(setting).apps, isNull);
    lock.listUnreadable = false;
    expect((await open()).isOn, isFalse);
  });

  test('deleting all data forgets the list', () async {
    final setting = await openOn();
    await settings.saveAllowList(null);
    await settings.saveFocusLock(false);

    await setting.reload();

    expect(setting.isOn, isFalse);
    expect(listOf(setting).apps, isNull);
    expect(lock.allowed, isNull);
  });
}
