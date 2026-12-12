import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/timer/session_end.dart';

/// The chime and vibration played when a session ends with the app open.
///
/// Everything that alerts the user takes an [Alerts] by constructor, so
/// tests can swap in a fake. The real implementation is `SystemAlerts`.
/// Platform errors come back as a [ServiceFailure], never thrown.
abstract interface class Alerts {
  /// Plays the session-end chime.
  Future<ServiceResult<void>> playChime();

  /// Vibrates the device in the pattern for [end], different for each so
  /// the user can tell by feel which session ended.
  Future<ServiceResult<void>> vibrate(SessionEnd end);
}
