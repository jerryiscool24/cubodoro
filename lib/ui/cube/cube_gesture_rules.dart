/// The named thresholds of the cube's swipe gestures (PRD "Gesture rules").
///
/// Kept apart from `AppTheme` so the view model can read them without
/// importing Material.
abstract final class CubeGestureRules {
  /// How far, in logical px, the finger must move before the drag locks to
  /// its dominant axis. A shorter drag is not a swipe.
  static const double directionLockDistance = 12;
}
