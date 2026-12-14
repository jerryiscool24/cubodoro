import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/helpers.dart';

const _size = 300.0;
const _red = Color(0xFFEF5350);

/// The golden matrix (#26): every face of a fresh install, in each state
/// the user sees it, in the app theme.
///
/// The Clock face has no timer, so it has one state. Each duration face is
/// shown idle, arming, running and in its last 60 s, saved as
/// `goldens/face_<minutes>_<state>.png`. Beyond it: a running focus face
/// with a task line, and a paused face. Goldens are compared on
/// Linux only (see test/flutter_test_config.dart and CONTRIBUTING.md).
void main() {
  setUpAll(loadAppFonts);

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

  /// A ring lit to [fraction], disposed after the test.
  ValueNotifier<double> lit(double fraction) {
    final notifier = ValueNotifier<double>(fraction);
    addTearDown(notifier.dispose);
    return notifier;
  }

  final theme = AppTheme.theme;

  testWidgets('the Clock face 3 rounds into a goal of 8 matches its '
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
      matchesGoldenFile('goldens/face_clock_idle.png'),
    );
  });

  for (final face in Face.defaults) {
    final total = face.duration.inSeconds;
    final color = Color(face.ringColor);
    final kind = switch (face.kind) {
      FaceKind.focus => 'focus',
      FaceKind.breakTime => 'break',
    };
    String golden(String state) => 'goldens/face_${face.minutes}_$state.png';

    group('the ${face.label} face', () {
      testWidgets('idle matches its golden', (tester) async {
        await pumpFace(
          tester,
          theme,
          FaceWidget(
            label: face.label,
            size: _size,
            ringColor: color,
            kind: kind,
            time: face.duration,
          ),
        );

        await expectLater(
          find.byType(FaceWidget),
          matchesGoldenFile(golden('idle')),
        );
      });

      testWidgets('arming matches its golden', (tester) async {
        // A third of the way through the arm.
        await pumpFace(
          tester,
          theme,
          FaceWidget(
            label: face.label,
            size: _size,
            ringColor: color,
            kind: kind,
            time: face.duration,
            ringLit: lit(1 / 3),
            status: 'starting',
          ),
        );

        await expectLater(
          find.byType(FaceWidget),
          matchesGoldenFile(golden('arming')),
        );
      });

      testWidgets('running matches its golden', (tester) async {
        // 37.5% of the session left (9:22 of 25 minutes), the ring
        // partway through a segment and a quarter into its glow pulse.
        final left = total * 3 ~/ 8;
        await pumpFace(
          tester,
          theme,
          FaceWidget(
            label: face.label,
            size: _size,
            ringColor: color,
            kind: kind,
            time: Duration(seconds: left),
            ringLit: lit(left / total),
            phase: const FaceCounting(),
          ),
        );
        await tester.pump(AppTheme.countdownPulse ~/ 4);

        await expectLater(
          find.byType(FaceWidget),
          matchesGoldenFile(golden('running')),
        );
      });

      testWidgets('in its last minute matches its golden', (tester) async {
        // 0:42 left: the ring warm, a quarter into its glow pulse, and
        // the digits growing into their pulse.
        await pumpFace(
          tester,
          theme,
          FaceWidget(
            label: face.label,
            size: _size,
            ringColor: color,
            kind: kind,
            time: const Duration(seconds: 42),
            ringLit: lit(42 / total),
            phase: const FaceCounting(lastMinute: true),
          ),
        );
        await tester.pump(AppTheme.countdownPulse ~/ 4);

        await expectLater(
          find.byType(FaceWidget),
          matchesGoldenFile(golden('last_minute')),
        );
      });
    });
  }

  // Beyond the matrix: a focus face running with a plan (#55).
  testWidgets('a running focus face with a task line matches its golden', (
    tester,
  ) async {
    // 9:22 left in the second of three sessions on a task whose name is
    // cut at 20 characters.
    await pumpFace(
      tester,
      theme,
      FaceWidget(
        label: '25',
        size: _size,
        ringColor: _red,
        time: const Duration(minutes: 9, seconds: 22),
        kind: 'focus',
        ringLit: lit(562 / 1500),
        status: 'session 2 of 3',
        task: 'Refactor the session…',
        phase: const FaceCounting(),
      ),
    );
    await tester.pump(AppTheme.countdownPulse ~/ 4);

    await expectLater(
      find.byType(FaceWidget),
      matchesGoldenFile('goldens/face_25_running_task.png'),
    );
  });

  // Beyond the matrix: pausing is the only other state a face shows.
  testWidgets('a paused duration face matches its golden', (tester) async {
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
        kind: 'focus',
        ringLit: lit,
        status: 'paused',
        phase: const FaceCounting(paused: true),
      ),
    );

    await expectLater(
      find.byType(FaceWidget),
      matchesGoldenFile('goldens/duration_face_paused.png'),
    );
  });
}
