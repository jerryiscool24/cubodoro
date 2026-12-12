import 'package:meta/meta.dart';

/// A count that belongs to one local calendar [day], such as today's focus
/// rounds: on any other day it reads as 0, so it starts again at local
/// midnight.
@immutable
final class DayCount {
  /// Creates a count of [count] on the local calendar day of [day]; the
  /// time of day does not matter.
  const new({required this.day, required this.count});

  /// Any time on the day the count belongs to.
  final DateTime day;

  /// How many on [day].
  final int count;

  /// The count as it reads at [now]: [count] on [day], 0 on any other day.
  int countOn(DateTime now) => _isSameDay(day, now) ? count : 0;

  /// The count with one more added at [now]: one more than it read then,
  /// belonging to [now]'s day.
  DayCount addOne(DateTime now) => DayCount(day: now, count: countOn(now) + 1);

  /// A copy with the given fields replaced.
  DayCount copyWith({DateTime? day, int? count}) =>
      DayCount(day: day ?? this.day, count: count ?? this.count);

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  bool operator ==(Object other) =>
      other is DayCount && _isSameDay(other.day, day) && other.count == count;

  @override
  int get hashCode => Object.hash(day.year, day.month, day.day, count);

  @override
  String toString() => 'DayCount(${day.year}-${day.month}-${day.day}: $count)';
}
