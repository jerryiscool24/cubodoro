import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/models/face_kind.dart';

/// A named vibration, so the user can tell by feel which session ended.
enum VibrationPattern {
  /// A focus session ended: time for a break.
  focusOver,

  /// A break ended: time to focus.
  breakOver;

  /// The pattern for the end of a session on a face of [kind].
  static VibrationPattern endOf(FaceKind kind) => switch (kind) {
    FaceKind.focus => focusOver,
    FaceKind.breakTime => breakOver,
  };
}

/// The chime and vibration played when a session ends with the app open.
///
/// Everything that alerts the user takes an [Alerts] by constructor, so
/// tests can swap in a fake. The real implementation is `SystemAlerts`.
/// Platform errors come back as a [ServiceFailure], never thrown.
abstract interface class Alerts {
  /// Plays the session-end chime.
  Future<ServiceResult<void>> playChime();

  /// Vibrates the device in [pattern].
  Future<ServiceResult<void>> vibrate(VibrationPattern pattern);
}
