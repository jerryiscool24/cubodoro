import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/helpers.dart';

void main() {
  testWidgets('app boots to the cube screen showing the Clock face', (
    tester,
  ) async {
    await tester.pumpWidget(
      CubodoroApp(providers: buildProviders(prefs: emptyPrefs())),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CubeView), findsOneWidget);
    expect(find.text('Clock'), findsOneWidget);
  });
}
