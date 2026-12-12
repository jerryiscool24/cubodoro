import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _manifest = 'android/app/src/main/AndroidManifest.xml';

void main() {
  final manifest = File(_manifest).readAsStringSync();

  // A session dies with the app process, so a notification restored after a
  // reboot would alert for a session that no longer exists.
  test('does not restore notifications after a reboot', () {
    expect(manifest, isNot(contains('RECEIVE_BOOT_COMPLETED')));
    expect(manifest, isNot(contains('ScheduledNotificationBootReceiver')));
  });

  test('still shows scheduled notifications', () {
    expect(manifest, contains('ScheduledNotificationReceiver'));
  });
}
