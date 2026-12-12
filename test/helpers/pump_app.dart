import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_haptics.dart';
import 'mocks.dart';

/// Boots the whole app through the real composition root.
extension PumpApp on WidgetTester {
  /// Pumps [CubodoroApp] with [clock] in place of the system clock,
  /// [haptics] (a [FakeHaptics] by default) in place of the device's haptic
  /// feedback and [prefs] (empty by default, as on a fresh install) in place
  /// of device storage, then waits for it to settle.
  Future<void> pumpApp({
    required Clock clock,
    Haptics? haptics,
    SharedPreferencesAsync? prefs,
  }) async {
    await pumpWidget(
      CubodoroApp(
        providers: buildProviders(
          clock: clock,
          haptics: haptics ?? FakeHaptics(),
          prefs: prefs ?? emptyPrefs(),
        ),
      ),
    );
    await pumpAndSettle();
  }
}
