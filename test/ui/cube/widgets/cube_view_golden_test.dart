import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('cube screen matches its golden', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpApp(clock: FakeClock(testNow));

    await expectLater(
      find.byType(CubeView),
      matchesGoldenFile('goldens/cube_view.png'),
    );
  });
}
