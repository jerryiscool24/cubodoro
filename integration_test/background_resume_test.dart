import 'package:cubodoro/data/services/system_clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/helpers/helpers.dart';
import '../test/ui/cube/widgets/cube_view_finders.dart';

/// Backgrounding and resuming on a device (#26): a running session keeps
/// time within 1 s of the wall clock.
///
/// Runs on the real system clock and waits in real time, so it proves the
/// timer catches up from the device's clock rather than counting frames.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// How long the app stays in the background.
  const away = Duration(seconds: 5);

  testWidgets('a running session keeps time across background and resume', (
    tester,
  ) async {
    await tester.pumpApp(clock: const SystemClock(), prefs: memoryPrefs());
    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');

    // Wait for the arm to end and the digits to tick over a second, so the
    // time shown is the exact time left.
    await _pumpUntil(tester, () => find.text('starting').evaluate().isEmpty);
    final first = digitsOn(tester, '25');
    await _pumpUntil(tester, () => digitsOn(tester, '25') != first);
    final before = _parse(digitsOn(tester, '25'));
    final wall = Stopwatch()..start();

    _goThrough(tester, const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    await tester.pump(away);
    _goThrough(tester, const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pump();
    final after = _parse(digitsOn(tester, '25'));
    wall.stop();

    final expected = before - wall.elapsed;
    expect(
      (after - expected).abs(),
      lessThanOrEqualTo(const Duration(seconds: 1)),
      reason:
          'showed $after after ${wall.elapsed} away from $before; '
          'expected about $expected',
    );
  });
}

/// Moves the app through lifecycle [states] in order, as the platform does
/// when it goes to or comes back from the background.
void _goThrough(WidgetTester tester, List<AppLifecycleState> states) {
  states.forEach(tester.binding.handleAppLifecycleStateChanged);
}

/// Pumps frames until [done], failing after about 10 s.
Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 600 && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(done(), isTrue, reason: 'timed out waiting');
}

/// The time in MM:SS [digits].
Duration _parse(String digits) {
  final [minutes, seconds] = digits.split(':').map(int.parse).toList();
  return Duration(minutes: minutes, seconds: seconds);
}
