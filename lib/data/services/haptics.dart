/// The app's haptic feedback.
///
/// Everything that buzzes the device takes a [Haptics] by constructor, so
/// tests can swap in a fake and check when feedback fires. The real
/// implementation is `SystemHaptics`.
abstract interface class Haptics {
  /// A light tick, as when the cube lands on a face.
  Future<void> lightTick();
}
