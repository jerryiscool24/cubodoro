import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/domain/timer/session_end.dart';

/// An [Alerts] for tests: records chimes and vibrations instead of playing
/// them.
final class FakeAlerts implements Alerts {
  /// How many times the chime played.
  int chimes = 0;

  /// The session end each vibration was for, in order.
  final vibrations = <SessionEnd>[];

  @override
  Future<ServiceResult<void>> playChime() async {
    chimes++;
    return const ServiceSuccess(null);
  }

  @override
  Future<ServiceResult<void>> vibrate(SessionEnd end) async {
    vibrations.add(end);
    return const ServiceSuccess(null);
  }
}
