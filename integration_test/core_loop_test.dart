import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

import '../test/helpers/helpers.dart';
import '../test/ui/cube/widgets/cube_view_finders.dart';

/// The core loop on a device (#26): flip to 25, count down, finish, and
/// auto-roll to the 5-minute break, which starts arming.
///
/// The whole app runs through the real composition root on real frames,
/// with a [FakeClock] in place of the system clock: the 25 minutes are
/// injected as a jump of the clock, so the run takes seconds.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('flip to 25, count down, finish and auto-roll to the break', (
    tester,
  ) async {
    final clock = FakeClock(testNow);
    await tester.pumpApp(clock: clock, prefs: memoryPrefs());
    expectFrontFace(clockLabel);

    // Flip up to the 25-minute focus face: it arms.
    await swipe(tester, const Offset(0, -120));
    expectFrontFace('25');
    expect(find.text('starting'), findsOneWidget);

    // The arm completes and the session counts down.
    clock.advance(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('starting'), findsNothing);
    expect(digitsOn(tester, '25'), '25:00');

    clock.advance(const Duration(minutes: 24));
    await tester.pump(const Duration(milliseconds: 16));
    expect(digitsOn(tester, '25'), '01:00');
    expect(ringOn(tester, '25').color, AppTheme.lastMinuteRingColor);

    // The session runs out: the cube hops, then rolls to the short break.
    clock.advance(const Duration(minutes: 1));
    await tester.pump(const Duration(milliseconds: 16));
    await _pumpUntilArming(tester, FaceSlot.first);

    expectFrontFace('5');
    expect(find.text('starting'), findsOneWidget);
    expect(digitsOn(tester, '5'), '05:00');
  });
}

/// Pumps frames until the cube rests on [slot] with its face arming: past
/// the finish's hop and the auto-roll that follows it.
Future<void> _pumpUntilArming(WidgetTester tester, FaceSlot slot) async {
  final model = tester.element(find.byType(CubeView)).read<CubeViewModel>();
  bool arrived() =>
      model.acceptsInput &&
      model.activeFace == slot &&
      model.timer is TimerArming;
  for (var i = 0; i < 600 && !arrived(); i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(arrived(), isTrue, reason: 'the cube did not roll to $slot');
}
