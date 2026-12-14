import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/services/system_clock.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/helpers.dart';

void main() {
  testWidgets('app boots to the cube screen showing the Clock face', (
    tester,
  ) async {
    final prefs = emptyPrefs();
    skipDailyScreens(prefs, const SystemClock());
    await tester.pumpWidget(
      CubodoroApp(providers: buildProviders(prefs: prefs)),
    );
    await tester.pumpAndSettle();
    // The cube opens the database file a frame after the launch gate
    // decides, on a timer that frame's pump has already passed.
    await tester.pump(Duration.zero);

    expect(find.byType(CubeView), findsOneWidget);
    expect(find.text('Clock'), findsOneWidget);
  });
}
