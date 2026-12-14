import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_log_result.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/helpers.dart';

/// The session log (#45): every session end is a record, and today's
/// rounds are the completed focus records ending on the Clock's local date.
void main() {
  late FakeClock clock;
  late DatabaseService database;
  late SessionRepository repository;

  setUp(() {
    clock = FakeClock(testNow);
    database = DatabaseService.inMemory();
    repository = SessionRepository(database: database, clock: clock);
  });

  tearDown(() => database.close());

  /// A 25-minute session on [slot], of [kind] as the face was when the
  /// session ended, ending [at] with [outcome].
  SessionRecord sessionOn(
    FaceSlot slot, {
    required DateTime at,
    FaceKind? kind,
    SessionOutcome outcome = SessionOutcome.completed,
  }) => SessionRecord(
    slot: slot,
    kind: kind ?? Face.defaults[slot.index - 1].kind,
    startedAt: at.subtract(const Duration(minutes: 25)),
    endedAt: at,
    planned: const Duration(minutes: 25),
    outcome: outcome,
  );

  /// A completed session on the default 25-minute focus face, ending now.
  SessionRecord focusRound() => sessionOn(FaceSlot.third, at: clock.now());

  test('counts no rounds today on an empty database', () async {
    expect(await repository.completedFocusRoundsToday(), 0);
  });

  test('each completed focus session is one more round today', () async {
    await repository.record(focusRound());
    clock.advance(const Duration(minutes: 30));
    await repository.record(focusRound());

    expect(await repository.completedFocusRoundsToday(), 2);
  });

  test("today's rounds survive a restart", () async {
    await repository.record(focusRound());

    final restarted = SessionRepository(database: database, clock: clock);
    expect(await restarted.completedFocusRoundsToday(), 1);
  });

  test('stopped, skipped and interrupted sessions never count', () async {
    for (final outcome in [
      SessionOutcome.stopped,
      SessionOutcome.skipped,
      SessionOutcome.interrupted,
    ]) {
      await repository.record(
        sessionOn(FaceSlot.third, at: clock.now(), outcome: outcome),
      );
    }

    expect(await repository.completedFocusRoundsToday(), 0);
  });

  test('a completed break does not count', () async {
    await repository.record(sessionOn(FaceSlot.first, at: clock.now()));

    expect(await repository.completedFocusRoundsToday(), 0);
  });

  test('a completed session on a face edited to focus counts', () async {
    await repository.record(
      sessionOn(FaceSlot.first, at: clock.now(), kind: FaceKind.focus),
    );

    expect(await repository.completedFocusRoundsToday(), 1);
  });

  test('a round still counts after its face is made a break', () async {
    await repository.record(focusRound());

    final faces = FacesRepository(database: database);
    await faces.saveFace(Face.defaults[2].copyWith(kind: FaceKind.breakTime));

    expect(await repository.completedFocusRoundsToday(), 1);
  });

  test('a break still does not count after its face is made focus', () async {
    await repository.record(sessionOn(FaceSlot.first, at: clock.now()));

    final faces = FacesRepository(database: database);
    await faces.saveFace(Face.defaults[0].copyWith(kind: FaceKind.focus));

    expect(await repository.completedFocusRoundsToday(), 0);
  });

  test('keeps whether each session was focus or a break', () async {
    final round = focusRound();
    final rest = sessionOn(FaceSlot.first, at: clock.now());
    await repository.record(round);
    await repository.record(rest);

    final saved = await repository.recordsRead(testNow);
    expect(
      [for (final record in saved) record.kind],
      [FaceKind.focus, FaceKind.breakTime],
    );
  });

  test('the count starts again from 0 after local midnight', () async {
    clock.setTo(DateTime(2026, 12, 12, 23, 59));
    await repository.record(focusRound());
    await repository.record(focusRound());

    clock.setTo(DateTime(2026, 12, 13, 0, 1));
    expect(await repository.completedFocusRoundsToday(), 0);

    await repository.record(focusRound());
    expect(await repository.completedFocusRoundsToday(), 1);
  });

  test("yesterday's last round still counts on its own day", () async {
    await repository.record(
      sessionOn(FaceSlot.third, at: DateTime(2026, 12, 11, 23, 59)),
    );

    expect(await repository.completedFocusRoundsToday(), 0);
    clock.setTo(DateTime(2026, 12, 11, 12));
    expect(await repository.completedFocusRoundsToday(), 1);
  });

  test('keeps every record of a day, in the order they ended', () async {
    final stopped = sessionOn(
      FaceSlot.fourth,
      at: DateTime(2026, 12, 12, 8),
      outcome: SessionOutcome.stopped,
    );
    final completed = sessionOn(FaceSlot.third, at: DateTime(2026, 12, 12, 9));
    final breakAfter = sessionOn(
      FaceSlot.first,
      at: DateTime(2026, 12, 12, 10),
    );
    await repository.record(breakAfter);
    await repository.record(stopped);
    await repository.record(completed);
    await repository.record(
      sessionOn(FaceSlot.third, at: DateTime(2026, 12, 13, 9)),
    );

    expect(await repository.recordsRead(DateTime(2026, 12, 12)), [
      stopped,
      completed,
      breakAfter,
    ]);
  });

  test('records are kept as UTC instants', () async {
    await repository.record(focusRound());

    final [saved] = await repository.recordsRead(testNow);
    expect(saved.startedAt.isUtc && saved.endedAt.isUtc, isTrue);
    expect(saved.endedAt, testNow.toUtc());
  });

  test('records are kept to the whole second', () async {
    final record = sessionOn(
      FaceSlot.third,
      at: testNow.add(const Duration(milliseconds: 1500)),
    );
    await repository.record(record);

    expect(await repository.recordsRead(testNow), [record]);
    expect(record.endedAt, testNow.add(const Duration(seconds: 1)).toUtc());
  });

  test('a failing database counts no rounds and records nothing', () async {
    await database.close();

    await expectLater(repository.record(focusRound()), completes);
    expect(await repository.completedFocusRoundsToday(), 0);
  });

  test(
    'reads a day of a failing database as unreadable, not throwing',
    () async {
      await database.close();

      expect(await repository.recordsOn(testNow), isA<SessionLogUnreadable>());
    },
  );
}
