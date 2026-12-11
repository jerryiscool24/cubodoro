import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:flutter_test/flutter_test.dart';

/// Boots the whole app through the real composition root.
extension PumpApp on WidgetTester {
  /// Pumps [CubodoroApp] with [clock] in place of the system clock, then
  /// waits for it to settle.
  Future<void> pumpApp({required Clock clock}) async {
    await pumpWidget(CubodoroApp(providers: buildProviders(clock: clock)));
    await pumpAndSettle();
  }
}
