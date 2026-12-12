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

  // The app works offline and never sends anything over the network (#44).
  test('does not ask for network access', () {
    expect(manifest, isNot(contains('android.permission.INTERNET')));
  });

  test('still shows scheduled notifications', () {
    expect(manifest, contains('ScheduledNotificationReceiver'));
  });
}
