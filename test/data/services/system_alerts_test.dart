import 'package:audioplayers/audioplayers.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/data/services/system_alerts.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAudioPlayer extends Mock implements AudioPlayer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the chime', () {
    late _MockAudioPlayer player;
    late SystemAlerts alerts;

    setUpAll(() => registerFallbackValue(AssetSource('')));

    setUp(() {
      player = _MockAudioPlayer();
      when(() => player.play(any(), ctx: any(named: 'ctx')))
          .thenAnswer((_) async {});
      alerts = SystemAlerts(newPlayer: () => player);
    });

    test('plays the bundled chime asset', () async {
      final result = await alerts.playChime();

      expect(result.isSuccess, isTrue);
      final source =
          verify(() => player.play(captureAny(), ctx: any(named: 'ctx')))
                  .captured
                  .single
              as AssetSource;
      expect(source.path, SystemAlerts.chimeAsset);
    });

    test('is a real asset of the app', () async {
      final asset = await rootBundle.load('assets/${SystemAlerts.chimeAsset}');

      expect(asset.lengthInBytes, greaterThan(0));
    });

    test('reuses one player', () async {
      var created = 0;
      alerts = SystemAlerts(newPlayer: () => (created++, player).$2);

      await alerts.playChime();
      await alerts.playChime();

      expect(created, 1);
    });

    test('returns a platform error as a failure instead of throwing', () async {
      when(() => player.play(any(), ctx: any(named: 'ctx')))
          .thenThrow(PlatformException(code: 'no audio'));

      final result = await alerts.playChime();

      expect(result, isA<ServiceFailure<void>>());
    });
  });

  group('vibration', () {
    late List<MethodCall> calls;

    setUp(() {
      calls = [];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
              calls.add(call);
              return null;
            });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
    });

    List<Object?> buzzes() => [for (final call in calls) call.arguments];

    testWidgets('focus-over is three long vibrations', (tester) async {
      final done = SystemAlerts().vibrate(VibrationPattern.focusOver);
      await tester.pump(const Duration(seconds: 2));

      expect((await done).isSuccess, isTrue);
      expect(buzzes(), [null, null, null]);
      expect(calls.map((c) => c.method).toSet(), {'HapticFeedback.vibrate'});
    });

    testWidgets('break-over is two heavy taps', (tester) async {
      final done = SystemAlerts().vibrate(VibrationPattern.breakOver);
      await tester.pump(const Duration(seconds: 2));

      expect((await done).isSuccess, isTrue);
      expect(buzzes(), [
        'HapticFeedbackType.heavyImpact',
        'HapticFeedbackType.heavyImpact',
      ]);
    });

    testWidgets('the patterns take time, so they feel distinct', (
      tester,
    ) async {
      final done = SystemAlerts().vibrate(VibrationPattern.focusOver);

      await tester.pump();
      expect(calls, hasLength(1));
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls, hasLength(2));
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls, hasLength(3));
      await done;
    });
  });

  test('focus and break sessions end with different patterns', () {
    expect(VibrationPattern.endOf(FaceKind.focus), VibrationPattern.focusOver);
    expect(
      VibrationPattern.endOf(FaceKind.breakTime),
      VibrationPattern.breakOver,
    );
  });
}
