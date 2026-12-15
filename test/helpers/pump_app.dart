import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/shown_today_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device_database.dart';
import 'fake_alerts.dart';
import 'fake_file_share_service.dart';
import 'fake_focus_lock.dart';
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
  /// the device's notifications, speaker and vibration, [fileShare] (a
  /// [FakeFileShareService] by default) in place of the share sheet and
  /// [focusLock] (a [FakeFocusLock] on a device that can't lock by default)
  /// in place of the platform's lock, then waits for it to settle.
  ///
  /// With [openOnCube] (the default) every daily screen reads as already
  /// shown today (see [skipDailyScreens]), so the app opens on the cube as
  /// on a relaunch later in the day. Launch gate tests pass false, and
  /// preferences that remember what they store (`memoryPrefs()`).
  Future<void> pumpApp({
    required Clock clock,
    Haptics? haptics,
    SharedPreferencesAsync? prefs,
    DatabaseService? database,
    Notifications? notifications,
    Alerts? alerts,
    FileShareService? fileShare,
    FocusLockService? focusLock,
    bool openOnCube = true,
  }) async {
    final storage = prefs ?? emptyPrefs();
    if (openOnCube) skipDailyScreens(storage as Mock, clock);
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
          focusLock: focusLock ?? FakeFocusLock(supported: false),
        ),
      ),
    );
    await pumpAndSettle();
  }
}

/// Makes every daily screen read as shown on [clock]'s day in [prefs], a
/// mocktail preferences mock, so the launch gate opens on the cube.
///
/// Only the reads are stubbed: what else [prefs] stores is unchanged.
void skipDailyScreens(Mock prefs, Clock clock) {
  final storage = prefs as SharedPreferencesAsync;
  final today = localDateKey(clock.now());
  for (final screen in DailyScreen.values) {
    when(() => storage.getString(ShownTodayRepository.keyFor(screen)))
        .thenAnswer((_) async => today);
  }
}
