import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device_database.dart';
import 'fake_alerts.dart';
import 'fake_file_share_service.dart';
import 'fake_haptics.dart';
import 'fake_notifications.dart';
import 'mocks.dart';

/// Boots the whole app through the real composition root.
extension PumpApp on WidgetTester {
  /// Pumps [CubodoroApp] with [clock] in place of the system clock,
  /// [haptics] (a [FakeHaptics] by default) in place of the device's haptic
  /// feedback, [prefs] (empty by default, as on a fresh install) in place
  /// of device storage, [database] (by default the in-memory database of the
  /// device with [prefs], see [deviceDatabase]) in place of the database
  /// file, [notifications] and [alerts] (fakes by default) in place of
  /// the device's notifications, speaker and vibration, and [fileShare] (a
  /// [FakeFileShareService] by default) in place of the share sheet, then
  /// waits for it to settle.
  Future<void> pumpApp({
    required Clock clock,
    Haptics? haptics,
    SharedPreferencesAsync? prefs,
    DatabaseService? database,
    Notifications? notifications,
    Alerts? alerts,
    FileShareService? fileShare,
  }) async {
    final storage = prefs ?? emptyPrefs();
    await pumpWidget(
      CubodoroApp(
        providers: buildProviders(
          clock: clock,
          haptics: haptics ?? FakeHaptics(),
          prefs: storage,
          database: database ?? deviceDatabase(storage),
          notifications: notifications ?? FakeNotifications(),
          alerts: alerts ?? FakeAlerts(),
          fileShare: fileShare ?? FakeFileShareService(),
        ),
      ),
    );
    await pumpAndSettle();
  }
}
