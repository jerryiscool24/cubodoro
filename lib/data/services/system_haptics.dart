import 'package:cubodoro/data/services/haptics.dart';
import 'package:flutter/services.dart';

/// The real [Haptics], backed by the platform's haptic feedback.
final class SystemHaptics implements Haptics {
  /// Creates haptics that buzz the device.
  const new();

  @override
  Future<void> lightTick() => HapticFeedback.lightImpact();
}
