import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = 300.0;

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('an idle duration face matches its $name golden', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 360)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Center(
              child: SizedBox.square(
                dimension: _size,
                child: FaceWidget(
                  label: '25',
                  size: _size,
                  ringColor: Color(0xFFEF5350),
                  time: Duration(minutes: 25),
                ),
              ),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(FaceWidget),
        matchesGoldenFile('goldens/duration_face_idle_$name.png'),
      );
    });
  }
}
