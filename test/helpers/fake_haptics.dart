import 'package:cubodoro/data/services/haptics.dart';

/// A [Haptics] for tests: counts ticks instead of buzzing.
final class FakeHaptics implements Haptics {
  /// How many light ticks have fired.
  int lightTicks = 0;

  @override
  Future<void> lightTick() async => lightTicks++;
}
