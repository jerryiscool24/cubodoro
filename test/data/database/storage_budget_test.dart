import 'dart:io';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/domain/models/day_recap.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/helpers.dart';

/// The storage budget (#60): after a year of daily use the database file
/// stays under 5 MB, and opening it plus its first query take under 50 ms.
///
/// The year is written through the repositories, as the app writes it, into
/// a database file in a temporary folder.
void main() {
  /// Days of use in the fake year.
  const days = 365;

  /// The database file's size limit.
  const sizeBudget = 5 * 1024 * 1024;

  /// The limit on opening the database and running its first query.
  const openBudget = Duration(milliseconds: 50);

  late Directory folder;
  late File file;

  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('cubodoro_storage_');
    file = File('${folder.path}/cubodoro.sqlite');
    await _writeYear(file, days: days, from: testNow);
  });

  tearDownAll(() => folder.delete(recursive: true));

  test('a year of daily use stays under 5 MB', () {
    final size = file.lengthSync();

    expect(
      size,
      lessThan(sizeBudget),
      reason: 'a year of use took ${size ~/ 1024} KB',
    );
  });

  test("opening the database and reading today's recap after a year "
      'takes under 50 ms', () async {
    // Warm up first on a throwaway in-memory database, so the time below
    // is the database's, not the test VM loading SQLite and compiling the
    // code on first use (a release build is compiled ahead of time).
    final warmUp = DatabaseService.inMemory();
    await _readRecap(warmUp, testNow);
    await warmUp.close();

    final lastDay = testNow.add(const Duration(days: days - 1));
    final watch = Stopwatch()..start();
    final database = DatabaseService(NativeDatabase(file));
    final recap = await _readRecap(database, lastDay);
    watch.stop();
    await database.close();

    // The last day of the year, as written: one of three tasks done, eight
    // Pomodoros of 25 minutes.
    expect(recap.tasksDone, 1);
    expect(recap.tasksPlanned, 3);
    expect(recap.pomodoros, 8);
    expect(recap.focusMinutes, 200);
    expect(
      watch.elapsed,
      lessThan(openBudget),
      reason: 'took ${watch.elapsedMilliseconds} ms',
    );
  });
}

/// [day]'s recap read from [database] as the recap screen reads it: the
/// plan, then the session log.
Future<DayRecap> _readRecap(DatabaseService database, DateTime day) async {
  final clock = FakeClock(day);
  final plan = await PlanRepository(database: database).planOn(day);
  final records = await SessionRepository(
    database: database,
    clock: clock,
  ).recordsRead(day);
  return DayRecap.of(plan: plan, records: records, day: day);
}

/// Writes [days] days of heavy daily use, starting on [from]'s day, into a
/// new database [file].
///
/// Each day plans three tasks at the longest title and estimate and
/// finishes the first; runs eight 25-minute focus rounds, each followed by
/// a break (15 minutes after the fourth and eighth, otherwise 5); and
/// stops one more focus session and skips one more break.
Future<void> _writeYear(
  File file, {
  required int days,
  required DateTime from,
}) async {
  final database = DatabaseService(NativeDatabase(file));
  final clock = FakeClock(from);
  final tasks = TaskRepository(database: database, clock: clock);
  final sessions = SessionRepository(database: database, clock: clock);
  try {
    for (var day = 0; day < days; day++) {
      final morning = DateTime(from.year, from.month, from.day + day, 9);
      clock.setTo(morning);
      final planned = [
        for (var order = 1; order <= Task.maxOrder; order++)
          switch (await tasks.addTask(
            morning,
            title: 'Task $order of day $day'.padRight(Task.maxTitleLength, '.'),
            estimate: Task.maxEstimate,
          )) {
            TaskSaved(:final task) => task,
            final failed => throw StateError('could not plan: $failed'),
          },
      ];

      var at = morning;
      Future<void> run(
        FaceSlot slot,
        FaceKind kind,
        int minutes, {
        SessionOutcome outcome = SessionOutcome.completed,
        int? taskId,
      }) async {
        final end = at.add(Duration(minutes: minutes));
        await sessions.record(
          SessionRecord(
            slot: slot,
            kind: kind,
            startedAt: at,
            endedAt: end,
            planned: Duration(minutes: minutes),
            outcome: outcome,
            taskId: taskId,
          ),
        );
        at = end;
      }

      for (var round = 1; round <= 8; round++) {
        await run(
          FaceSlot.third,
          FaceKind.focus,
          25,
          taskId: planned[(round - 1) ~/ Task.maxEstimate].id,
        );
        final long = round % 4 == 0;
        await run(
          long ? FaceSlot.second : FaceSlot.first,
          FaceKind.breakTime,
          long ? 15 : 5,
        );
      }
      await run(
        FaceSlot.third,
        FaceKind.focus,
        25,
        outcome: SessionOutcome.stopped,
      );
      await run(
        FaceSlot.first,
        FaceKind.breakTime,
        5,
        outcome: SessionOutcome.skipped,
      );
      await tasks.saveTask(planned.first.copyWith(status: TaskStatus.done));
    }
  } finally {
    await tasks.dispose();
    await database.close();
  }
}
