import 'dart:async';

import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/day_count.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:flutter/foundation.dart';

/// Auto cycle (#19): which break face a finished focus round rolls the cube
/// to, if any. Owned by `CubeViewModel`, which does the rolling.
///
/// Whether it is on is stored in the [SettingsRepository] and starts
/// loading when this is created.
class AutoCycle extends ChangeNotifier {
  /// Creates the auto cycle, on until its stored setting is loaded.
  new({required this._settingsRepository, required this._clock}) {
    unawaited(reload());
  }

  /// Focus rounds that finish before a long break.
  static const roundsPerLongBreak = 4;

  final SettingsRepository _settingsRepository;
  final Clock _clock;
  bool _isOn = true;
  bool _disposed = false;

  /// Focus rounds completed since the last long break, today.
  late DayCount _rounds = DayCount(day: _clock.now(), count: 0);

  /// Whether a finished focus session rolls the cube to a break face.
  bool get isOn => _isOn;

  /// Turns auto cycle on or off, and stores the choice.
  Future<void> setOn(bool on) async {
    _isOn = on;
    notifyListeners();
    await _settingsRepository.saveAutoCycle(on);
  }

  /// A focus session just ran out: while on, counts it and picks the short
  /// break face among [faces], or the long one after every
  /// [roundsPerLongBreak]th round. The count starts afresh at local
  /// midnight and after a long break.
  ///
  /// With [isRound] false, as after an interrupted session, it isn't counted
  /// and gets the short break.
  ///
  /// Returns null when off or when no face is a break face.
  FaceSlot? breakAfterFocus(Iterable<Face> faces, {bool isRound = true}) {
    if (!_isOn) return null;
    if (!isRound) return _breakFace(faces, longest: false)?.slot;
    _rounds = _rounds.addOne(_clock.now());
    final long = _rounds.count >= roundsPerLongBreak;
    if (long) _rounds = _rounds.copyWith(count: 0);
    return _breakFace(faces, longest: long)?.slot;
  }

  /// The break face with the longest (or shortest) duration, or null if
  /// there is none.
  static Face? _breakFace(Iterable<Face> faces, {required bool longest}) {
    final breaks = faces.where((f) => f.kind == FaceKind.breakTime);
    if (breaks.isEmpty) return null;
    return breaks.reduce(
      (best, face) =>
          (longest ? face.minutes > best.minutes : face.minutes < best.minutes)
          ? face
          : best,
    );
  }

  /// Loads the stored values again, as after a backup replaced them.
  Future<void> reload() async {
    final on = await _settingsRepository.loadAutoCycle();
    if (_disposed) return;
    _isOn = on;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
