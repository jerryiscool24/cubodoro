import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final face = Face.defaults[2];
  final start = DateTime(2026, 12, 12, 9);

  test('the arm lasts one and a half seconds', () {
    expect(TimerArming.duration, const Duration(milliseconds: 1500));
  });

  group('arming a face at 9:00', () {
    final arming = TimerArming(face: face, since: start);

    test('has made no progress at the start', () {
      expect(arming.progressAt(start), 0);
      expect(arming.isCompleteAt(start), isFalse);
    });

    test('is halfway after 0.75 s', () {
      expect(arming.progressAt(start.add(_ms(750))), 0.5);
    });

    test('is not complete at 1.4 s', () {
      expect(arming.isCompleteAt(start.add(_ms(1400))), isFalse);
    });

    test('is complete at 1.5 s, and stays at full progress after', () {
      expect(arming.isCompleteAt(start.add(_ms(1500))), isTrue);
      expect(arming.progressAt(start.add(_ms(1500))), 1);
      expect(arming.progressAt(start.add(const Duration(minutes: 1))), 1);
    });

    test('starts a session at the time it completes', () {
      expect(arming.start(), Session.start(face, at: start.add(_ms(1500))));
    });
  });

  test('session states are equal only in the same state and session', () {
    final session = Session.start(face, at: start);
    final later = Session.start(face, at: start.add(_ms(1)));

    expect(TimerRunning(session), TimerRunning(session));
    expect(TimerRunning(session).hashCode, TimerRunning(session).hashCode);
    expect(TimerRunning(session), isNot(TimerPaused(session)));
    expect(TimerPaused(session), isNot(TimerFinished(session)));
    expect(TimerFinished(session), isNot(TimerFinished(later)));
  });

  test('every state but idle names the face it is on', () {
    final session = Session.start(face, at: start);
    String? describe(TimerState state) => switch (state) {
      TimerIdle() => null,
      TimerArming(:final face) => face.label,
      TimerRunning(:final session) ||
      TimerPaused(:final session) ||
      TimerFinished(:final session) => session.face.label,
    };

    expect(describe(const TimerIdle()), isNull);
    expect(describe(TimerArming(face: face, since: start)), '25');
    expect(describe(TimerRunning(session)), '25');
    expect(describe(TimerPaused(session)), '25');
    expect(describe(TimerFinished(session)), '25');
    expect(TimerRunning(session).face, face);
    expect(const TimerIdle().face, isNull);
  });
}

Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);
