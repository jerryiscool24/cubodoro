import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/domain/models/day_plan.dart';
import 'package:flutter/foundation.dart';

/// Reads the day plans. Tasks are added, changed and removed through
/// `TaskRepository`, whose `changed` stream says when to read again.
class PlanRepository {
  /// Creates the repository over the app's [_database].
  const new({required this._database});

  final DatabaseService _database;

  /// The plan of the local day of [day]; with no tasks if nothing is
  /// planned. An unreadable database reads as nothing planned rather than
  /// failing the screen.
  Future<DayPlan> planOn(DateTime day) async {
    final date = localDateKey(day);
    try {
      return DayPlan(date: date, tasks: await _database.tasksOn(date));
    } on Object catch (error) {
      debugPrint('PlanRepository: reading $date as unplanned ($error)');
      return DayPlan(date: date, tasks: const []);
    }
  }
}
