import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

import 'helpers.dart';

void main() {
  testWidgets('pumpApp wires the given clock into the app', (tester) async {
    final clock = FakeClock(DateTime(2026, 12, 12, 9));

    await tester.pumpApp(clock: clock);

    final context = tester.element(find.byType(CubeView));
    expect(context.read<Clock>(), same(clock));
  });

  test('MockClock can be stubbed and verified', () {
    final clock = MockClock();
    when(clock.now).thenReturn(DateTime(2026, 12, 12, 9));

    expect(clock.now(), DateTime(2026, 12, 12, 9));
    verify(clock.now).called(1);
  });
}
