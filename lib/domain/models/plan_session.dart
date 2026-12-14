import 'package:meta/meta.dart';

/// Which session of a planned task a focus round is: session [number] of
/// [of], the task's estimate. [number] can pass [of] when a task takes
/// longer than planned.
@immutable
final class PlanSession {
  /// Session [number] of [of].
  const new({required this.number, required this.of});

  /// Which session this is, from 1.
  final int number;

  /// How many sessions the task was estimated at.
  final int of;

  /// A copy with the given fields replaced.
  PlanSession copyWith({int? number, int? of}) =>
      PlanSession(number: number ?? this.number, of: of ?? this.of);

  @override
  bool operator ==(Object other) =>
      other is PlanSession && other.number == number && other.of == of;

  @override
  int get hashCode => Object.hash(number, of);

  @override
  String toString() => 'PlanSession($number of $of)';
}
