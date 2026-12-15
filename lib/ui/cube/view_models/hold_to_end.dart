import 'package:cubodoro/data/services/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Times a finger held on the Clock face to end a locked session (#62),
/// by the [Clock]. Owned by `LockedFocus`.
class HoldToEnd {
  /// Creates the hold; [_onHeld] is called once it has lasted [duration].
  new({required this._clock, required this._onHeld}) {
    _ticker = Ticker((_) => _onTick());
  }

  /// How long the finger must stay down.
  static const Duration duration = Duration(seconds: 3);

  final Clock _clock;
  final VoidCallback _onHeld;
  late final Ticker _ticker;
  final _progress = ValueNotifier<double>(0);
  DateTime? _since;

  /// How far through the hold the finger is, 0 (none) to 1. Changes every
  /// frame of a hold.
  ValueListenable<double> get progress => _progress;

  /// The finger touched down: starts the hold over.
  void start() {
    cancel();
    _since = _clock.now();
    _ticker.start();
  }

  /// The finger lifted or moved away: gives the hold up.
  void cancel() {
    _since = null;
    _ticker.stop();
    _progress.value = 0;
  }

  void _onTick() {
    final since = _since;
    if (since == null) return;
    final held = _clock.now().difference(since);
    if (held >= duration) {
      cancel();
      _onHeld();
    } else {
      final fraction = held.inMicroseconds / duration.inMicroseconds;
      _progress.value = fraction.clamp(0, 1);
    }
  }

  /// Stops the hold for good.
  void dispose() {
    _ticker.dispose();
    _progress.dispose();
  }
}
