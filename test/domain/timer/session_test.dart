import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final face = Face.defaults[2]; // 25 minutes
  final start = DateTime(2026, 12, 12, 9);

  group('a session started at 9:00 on a 25-minute face', () {
    final session = Session.start(face, at: start);

    test('ends at 9:25', () {
      expect(session.face, face);
      expect(session.startedAt, start);
      expect(session.endsAt, DateTime(2026, 12, 12, 9, 25));
      expect(session.total, const Duration(minutes: 25));
    });

    test('has 25 minutes left at the start', () {
      expect(session.remainingAt(start), const Duration(minutes: 25));
    });

    test('has 10 minutes left at 9:15', () {
      expect(
        session.remainingAt(DateTime(2026, 12, 12, 9, 15)),
        const Duration(minutes: 10),
      );
    });

    test('never has less than nothing left', () {
      expect(session.remainingAt(DateTime(2026, 12, 12, 11)), Duration.zero);
    });

    test('has all of itself left at the start and a fifth at 9:20', () {
      expect(session.fractionLeftAt(start), 1);
      expect(session.fractionLeftAt(DateTime(2026, 12, 12, 9, 20)), 0.2);
      expect(session.fractionLeftAt(DateTime(2026, 12, 12, 11)), 0);
    });

    test('is over at 9:25 and not a moment before', () {
      expect(session.isOverAt(DateTime(2026, 12, 12, 9, 24, 59, 999)), isFalse);
      expect(session.isOverAt(DateTime(2026, 12, 12, 9, 25)), isTrue);
    });
  });

  test('a paused session keeps its paused remaining time', () {
    final paused = Session(
      face: face,
      startedAt: start,
      endsAt: DateTime(2026, 12, 12, 9, 25),
      pausedRemaining: const Duration(minutes: 7),
    );

    expect(paused.isPaused, isTrue);
    expect(
      paused.remainingAt(DateTime(2026, 12, 12, 12)),
      const Duration(minutes: 7),
    );
    expect(paused.isOverAt(DateTime(2026, 12, 12, 12)), isFalse);
  });

  group('pausing at 9:10 and resuming at 9:40', () {
    final session = Session.start(face, at: start);
    final paused = session.pauseAt(DateTime(2026, 12, 12, 9, 10));
    final resumed = paused.resumeAt(DateTime(2026, 12, 12, 9, 40));

    test('holds the 15 minutes that were left while paused', () {
      expect(paused.isPaused, isTrue);
      expect(
        paused.remainingAt(DateTime(2026, 12, 12, 9, 30)),
        const Duration(minutes: 15),
      );
    });

    test('runs on from 15 minutes left, ending at 9:55', () {
      expect(resumed.isPaused, isFalse);
      expect(resumed.endsAt, DateTime(2026, 12, 12, 9, 55));
      expect(
        resumed.remainingAt(DateTime(2026, 12, 12, 9, 45)),
        const Duration(minutes: 10),
      );
    });

    test('keeps the face, start and full length', () {
      expect(resumed.face, face);
      expect(resumed.startedAt, start);
      expect(resumed.total, const Duration(minutes: 25));
    });
  });

  test('copyWith changes only the given fields', () {
    final session = Session.start(face, at: start);

    final copy = session.copyWith(pausedRemaining: const Duration(minutes: 3));

    expect(copy.face, face);
    expect(copy.startedAt, start);
    expect(copy.endsAt, session.endsAt);
    expect(copy.pausedRemaining, const Duration(minutes: 3));
    expect(session.copyWith(), session);
  });
}
