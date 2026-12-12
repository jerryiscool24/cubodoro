import 'package:audioplayers/audioplayers.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/timer/session_end.dart';
import 'package:flutter/services.dart';

/// The real [Alerts]: the chime through `audioplayers`, vibrations through
/// the platform's haptic feedback.
///
/// The chime is the bundled placeholder [chimeAsset]; swapping that file
/// changes the sound and touches nothing else. It ducks other audio rather
/// than stopping it, and stays quiet when the device is silenced.
final class SystemAlerts implements Alerts {
  /// Creates the service. [newPlayer] is for tests; by default a real
  /// [AudioPlayer] is created the first time the chime plays.
  new({AudioPlayer Function()? newPlayer})
    : _newPlayer = newPlayer ?? AudioPlayer.new;

  /// The chime, relative to the `assets/` folder as `audioplayers` expects.
  static const chimeAsset = 'audio/chime.wav';

  /// The pattern for [end] as a list of (wait before, buzz) steps:
  /// focus-over is three long buzzes, break-over a quick double tap.
  static List<(Duration, _Buzz)> _steps(SessionEnd end) => switch (end) {
    SessionEnd.focusOver => const [
      (Duration.zero, _Buzz.long),
      (Duration(milliseconds: 500), _Buzz.long),
      (Duration(milliseconds: 500), _Buzz.long),
    ],
    SessionEnd.breakOver => const [
      (Duration.zero, _Buzz.tap),
      (Duration(milliseconds: 150), _Buzz.tap),
    ],
  };

  static const _name = 'SystemAlerts';

  final AudioPlayer Function() _newPlayer;
  AudioPlayer? _player;

  @override
  Future<ServiceResult<void>> playChime() => guardService(_name, () async {
    final player = _player ??= _newPlayer();
    await player.play(
      AssetSource(chimeAsset),
      ctx: AudioContextConfig(
        focus: AudioContextConfigFocus.duckOthers,
        respectSilence: true,
      ).build(),
    );
  });

  @override
  Future<ServiceResult<void>> vibrate(SessionEnd end) =>
      guardService(_name, () async {
        for (final (wait, buzz) in _steps(end)) {
          if (wait > Duration.zero) await Future<void>.delayed(wait);
          switch (buzz) {
            case _Buzz.long:
              await HapticFeedback.vibrate();
            case _Buzz.tap:
              await HapticFeedback.heavyImpact();
          }
        }
      });
}

/// One step of a vibration pattern.
enum _Buzz {
  /// The platform's standard vibration.
  long,

  /// A short, heavy haptic tap.
  tap,
}
