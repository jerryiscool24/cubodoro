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

    test('is over at 9:25 and not a moment before', () {
      expect(
        session.isOverAt(DateTime(2026, 12, 12, 9, 24, 59, 999)),
        isFalse,
      );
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
}
