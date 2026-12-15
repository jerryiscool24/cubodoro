import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Shared mocktail mocks for services. Add one per platform service as it
// lands (notifications, alerts, prefs) so every test stubs the same type.

/// A mocktail [Clock], for tests that need to verify how time is read.
///
/// Prefer `FakeClock` when a test only needs to control time.
class MockClock extends Mock implements Clock;

/// A mocktail [Haptics], for tests that need to stub or verify feedback.
///
/// Prefer `FakeHaptics` when a test only needs to count ticks.
class MockHaptics extends Mock implements Haptics;

/// A mocktail [Notifications], for tests that need to stub failures.
///
/// Prefer `FakeNotifications` when a test only needs to see what was
/// scheduled.
class MockNotifications extends Mock implements Notifications;

/// A mocktail [Alerts], for tests that need to stub failures.
///
/// Prefer `FakeAlerts` when a test only needs to see what played.
class MockAlerts extends Mock implements Alerts;

/// A mocktail [SharedPreferencesAsync], so tests never touch the platform.
///
/// Use `emptyPrefs()` for one that has nothing stored.
class MockSharedPreferencesAsync extends Mock implements SharedPreferencesAsync;

/// Preferences with nothing stored, as on a fresh install.
MockSharedPreferencesAsync emptyPrefs() {
  final prefs = MockSharedPreferencesAsync();
  when(() => prefs.getString(any())).thenAnswer((_) async => null);
  when(() => prefs.getBool(any())).thenAnswer((_) async => null);
  when(() => prefs.getInt(any())).thenAnswer((_) async => null);
  when(() => prefs.clear(allowList: any(named: 'allowList')))
      .thenAnswer((_) async {});
  return prefs;
}

/// A mocktail [DatabaseService], for tests that need a build at another
/// schema version than this one.
///
/// Prefer `DatabaseService.inMemory()` or `deviceDatabase(prefs)` whenever
/// a real database will do.
class MockDatabaseService extends Mock implements DatabaseService;
