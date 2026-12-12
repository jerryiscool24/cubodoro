import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = 300.0;
const _red = Color(0xFFEF5350);

void main() {
  /// Pumps [face] in [theme] on a 360 px screen.
  Future<void> pumpFace(
    WidgetTester tester,
    ThemeData theme,
    FaceWidget face,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 360)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(
            child: SizedBox.square(dimension: _size, child: face),
          ),
        ),
      ),
    );
  }

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('a Clock face 3 rounds into a goal of 8 matches its $name '
        'golden', (tester) async {
      await pumpFace(
        tester,
        theme,
        const FaceWidget(
          label: 'Clock',
          size: _size,
          dailyRounds: (
            rounds: 3,
            goal: 8,
            semanticsLabel: '3 of 8 focus rounds today',
          ),
        ),
      );

      await expectLater(
        find.byType(FaceWidget),
        matchesGoldenFile('goldens/clock_face_partial_rounds_$name.png'),
      );
    });

    testWidgets('an idle duration face matches its $name golden', (
      tester,
    ) async {
      await pumpFace(
        tester,
        theme,
        const FaceWidget(
          label: '25',
          size: _size,
          ringColor: _red,
          time: Duration(minutes: 25),
        ),
      );

      await expectLater(
        find.byType(FaceWidget),
        matchesGoldenFile('goldens/duration_face_idle_$name.png'),
      );
    });

    testWidgets('an arming duration face matches its $name golden', (
      tester,
    ) async {
      // A third of the way through the arm.
      final lit = ValueNotifier<double>(1 / 3);
      addTearDown(lit.dispose);
      await pumpFace(
        tester,
        theme,
        FaceWidget(
          label: '25',
          size: _size,
          ringColor: _red,
          time: const Duration(minutes: 25),
          ringLit: lit,
          status: 'starting',
        ),
      );

      await expectLater(
        find.byType(FaceWidget),
        matchesGoldenFile('goldens/duration_face_arming_$name.png'),
      );
    });

    testWidgets('a running duration face matches its $name golden', (
      tester,
    ) async {
      // 9:22 left of 25 minutes, the ring partway through a segment.
      final lit = ValueNotifier<double>(562 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(
        tester,
        theme,
        FaceWidget(
          label: '25',
          size: _size,
          ringColor: _red,
          time: const Duration(minutes: 9, seconds: 22),
          ringLit: lit,
        ),
      );

      await expectLater(
        find.byType(FaceWidget),
        matchesGoldenFile('goldens/duration_face_running_$name.png'),
      );
    });

    testWidgets('a paused duration face matches its $name golden', (
      tester,
    ) async {
      // Paused with 9:22 left: the ring holds, the digits dim.
      final lit = ValueNotifier<double>(562 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(
        tester,
        theme,
        FaceWidget(
          label: '25',
          size: _size,
          ringColor: _red,
          time: const Duration(minutes: 9, seconds: 22),
          ringLit: lit,
          status: 'paused',
          paused: true,
        ),
      );

      await expectLater(
        find.byType(FaceWidget),
        matchesGoldenFile('goldens/duration_face_paused_$name.png'),
      );
    });

    testWidgets('a duration face in its last minute matches its $name '
        'golden', (tester) async {
      // 0:42 left of 25 minutes: the ring warm, a quarter into its glow
      // pulse, and the digits growing into their pulse.
      final lit = ValueNotifier<double>(42 / 1500);
      addTearDown(lit.dispose);
      await pumpFace(
        tester,
        theme,
        FaceWidget(
          label: '25',
          size: _size,
          ringColor: _red,
          time: const Duration(seconds: 42),
          ringLit: lit,
          countingDown: true,
          lastMinute: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await expectLater(
        find.byType(FaceWidget),
        matchesGoldenFile('goldens/duration_face_last_minute_$name.png'),
      );
    });
  }
}
