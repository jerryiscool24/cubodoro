import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/service_result.dart';

/// An [Alerts] for tests: records chimes and vibrations instead of playing
/// them.
final class FakeAlerts implements Alerts {
  /// How many times the chime played.
  int chimes = 0;

  /// Every vibration pattern played, in order.
  final vibrations = <VibrationPattern>[];

  @override
  Future<ServiceResult<void>> playChime() async {
    chimes++;
    return const ServiceSuccess(null);
  }

  @override
  Future<ServiceResult<void>> vibrate(VibrationPattern pattern) async {
    vibrations.add(pattern);
    return const ServiceSuccess(null);
  }
}
