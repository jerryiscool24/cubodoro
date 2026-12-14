import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:drift/drift.dart';

/// The day plans' tasks in the app's database: `DatabaseService.tasks`.
///
/// Repositories are its only callers, through `DatabaseService`.
class TaskQueries {
  /// Queries the database [_db] gives once it is ready.
  const new(this._db);

  final Future<AppDatabase> Function() _db;

  /// The tasks of the plan of [date] (`YYYY-MM-DD`), by order; none if
  /// nothing is planned that day.
  Future<List<Task>> on(String date) async {
    final db = await _db();
    final rows =
        await (db.select(db.tasks)
              ..where((task) => task.planDate.equals(date))
              ..orderBy([(task) => OrderingTerm(expression: task.order)]))
            .get();
    return [for (final row in rows) ?_taskOf(row)];
  }

  /// Stores [task] in the plan of [date], making the plan (as made at
  /// [createdAt]) if the day has none, and returns it with its new id.
  Future<Task> add(
    String date,
    Task task, {
    required DateTime createdAt,
  }) async {
    final db = await _db();
    return await db.transaction(() async {
      await db
          .into(db.plans)
          .insert(
            PlansCompanion.insert(date: date, createdAt: createdAt),
            mode: InsertMode.insertOrIgnore,
          );
      final id = await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              planDate: date,
              order: task.order,
              title: task.title,
              estimate: task.estimate,
              status: task.status.name,
              carriedFrom: Value(task.carriedFrom),
            ),
          );
      return task.copyWith(id: id);
    });
  }

  /// Stores [task] in place of the stored task with its id. Throws an
  /// [ArgumentError] for a task never stored, which has no id.
  Future<void> update(Task task) async {
    final id = task.id ?? (throw ArgumentError.value(task, 'task', 'Unstored'));
    final db = await _db();
    await (db.update(db.tasks)..where((row) => row.id.equals(id))).write(
      TasksCompanion(
        order: Value(task.order),
        title: Value(task.title),
        estimate: Value(task.estimate),
        status: Value(task.status.name),
        carriedFrom: Value(task.carriedFrom),
      ),
    );
  }

  /// Stores each of [tasks] as [update] does: all of them or none.
  Future<void> updateAll(List<Task> tasks) async {
    final db = await _db();
    await db.transaction(() async {
      for (final task in tasks) {
        await update(task);
      }
    });
  }

  /// Stores [task] in the plan of [date] as [add] does, and marks the
  /// stored task with [originalId], which it was carried over from,
  /// carried. Both happen or neither does.
  Future<Task> addCarried(
    String date,
    Task task, {
    required int originalId,
    required DateTime createdAt,
  }) async {
    final db = await _db();
    return await db.transaction(() async {
      final added = await add(date, task, createdAt: createdAt);
      await (db.update(db.tasks)..where((row) => row.id.equals(originalId)))
          .write(TasksCompanion(status: Value(TaskStatus.carried.name)));
      return added;
    });
  }

  /// The open tasks of the plans from [from] up to, not including, [to]
  /// (both `YYYY-MM-DD`), each with its plan's date: by date, then order.
  Future<List<({String date, Task task})>> openBetween(
    String from,
    String to,
  ) async {
    final db = await _db();
    final rows =
        await (db.select(db.tasks)
              ..where(
                (task) =>
                    task.status.equals(TaskStatus.open.name) &
                    task.planDate.isBiggerOrEqualValue(from) &
                    task.planDate.isSmallerThanValue(to),
              )
              ..orderBy([
                (task) => OrderingTerm(expression: task.planDate),
                (task) => OrderingTerm(expression: task.order),
              ]))
            .get();
    return [
      for (final row in rows)
        if (_taskOf(row) case final task?) (date: row.planDate, task: task),
    ];
  }

  /// Marks every open task of the plans before [date] (`YYYY-MM-DD`)
  /// expired.
  Future<void> expireOpenBefore(String date) async {
    final db = await _db();
    await (db.update(db.tasks)..where(
          (task) =>
              task.status.equals(TaskStatus.open.name) &
              task.planDate.isSmallerThanValue(date),
        ))
        .write(TasksCompanion(status: Value(TaskStatus.expired.name)));
  }

  /// How many completed focus rounds are logged against each of [taskIds];
  /// a task with none is left out.
  Future<Map<int, int>> completedFocusRounds(Iterable<int> taskIds) async {
    final db = await _db();
    final sessions = db.sessions;
    final count = sessions.id.count();
    final query = db.selectOnly(sessions)
      ..addColumns([sessions.taskId, count])
      ..where(
        sessions.taskId.isIn(taskIds) &
            sessions.outcome.equalsValue(SessionOutcome.completed) &
            // faceKindNames names every FaceKind.
            sessions.kind.equals(faceKindNames[FaceKind.focus]!),
      )
      ..groupBy([sessions.taskId]);
    return {
      for (final row in await query.get())
        ?row.read(sessions.taskId): row.read(count) ?? 0,
    };
  }

  /// Deletes the task with [id], moving the tasks after it in its plan up
  /// one place so the order has no gap.
  ///
  /// A task carried over from an earlier plan puts its original, the
  /// carried task of that plan with the same title, back to open, so it is
  /// offered again.
  Future<void> remove(int id) async {
    final db = await _db();
    await db.transaction(() async {
      final row = await (db.select(
        db.tasks,
      )..where((task) => task.id.equals(id))).getSingleOrNull();
      if (row == null) return;
      await (db.delete(db.tasks)..where((task) => task.id.equals(id))).go();
      if (row.carriedFrom case final from?) {
        await _reopenOriginal(db, from: from, title: row.title);
      }
      await db.customUpdate(
        'UPDATE tasks SET "order" = "order" - 1 '
        'WHERE plan_date = ? AND "order" > ?',
        variables: [
          Variable.withString(row.planDate),
          Variable.withInt(row.order),
        ],
        updates: {db.tasks},
      );
    });
  }

  /// Puts the carried task titled [title] in the plan of [from] back to
  /// open: the first by order, should the plan hold two alike.
  Future<void> _reopenOriginal(
    AppDatabase db, {
    required String from,
    required String title,
  }) async {
    final original =
        await (db.select(db.tasks)
              ..where(
                (task) =>
                    task.planDate.equals(from) &
                    task.status.equals(TaskStatus.carried.name) &
                    task.title.equals(title),
              )
              ..orderBy([(task) => OrderingTerm(expression: task.order)])
              ..limit(1))
            .getSingleOrNull();
    if (original == null) return;
    await (db.update(db.tasks)..where((task) => task.id.equals(original.id)))
        .write(TasksCompanion(status: Value(TaskStatus.open.name)));
  }
}

Task? _taskOf(TaskRow row) {
  final status = TaskStatus.values.asNameMap()[row.status];
  if (status == null) return null;
  return Task(
    id: row.id,
    order: row.order,
    title: row.title,
    estimate: row.estimate,
    status: status,
    carriedFrom: row.carriedFrom,
  );
}
