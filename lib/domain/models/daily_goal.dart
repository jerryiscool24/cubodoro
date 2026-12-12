/// The bounds of the daily goal: how many focus rounds the user aims for
/// each day (see docs/adr/0001-daily-goal-range.md).
abstract final class DailyGoal {
  /// The smallest goal the user can set.
  static const int min = 1;

  /// The largest goal the user can set: two full rows of dots.
  static const int max = 16;

  /// The goal until the user sets one.
  static const int standard = 8;

  /// Whether [goal] is within [min] to [max].
  static bool allows(int goal) => goal >= min && goal <= max;
}
