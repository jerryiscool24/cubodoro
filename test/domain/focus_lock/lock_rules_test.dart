import 'package:cubodoro/domain/focus_lock/lock_change.dart';
import 'package:cubodoro/domain/focus_lock/lock_effect.dart';
import 'package:cubodoro/domain/focus_lock/lock_rules.dart';
import 'package:cubodoro/domain/focus_lock/lock_scene.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// What Focus lock does to a session (#62), as plain rules: a change and
/// the scene go in, the next rules and the effects come out.
void main() {
  final start = DateTime(2026, 12, 12, 9);
  final rest = Face.defaults[0];
  final focus = Face.defaults[2];
  final otherFocus = Face.defaults[3];
  final session = Session.start(focus, at: start);
  final next = Session.start(focus, at: start.add(const Duration(hours: 1)));
  final paused = session.pauseAt(start.add(const Duration(minutes: 1)));

  /// [session] running with Focus lock on and the Clock face in front,
  /// unless said otherwise.
  LockScene scene({
    TimerState? timer,
    Face? front,
    bool isOn = true,
    bool inBackground = false,
    bool pinsApp = false,
    bool isLockPending = false,
    bool isLockOverdue = false,
  }) => LockScene(
    timer: timer ?? TimerRunning(session),
    front: front,
    isOn: isOn,
    inBackground: inBackground,
    pinsApp: pinsApp,
    isLockPending: isLockPending,
    isLockOverdue: isLockOverdue,
  );

  /// The rules once [session]'s lock took hold.
  LockRules held() => const LockRules()
      .on(LockAnswered(session, holds: true), scene(front: focus))
      .rules;

  group('a landing', () {
    List<LockEffect> landing(LockRules rules, LockScene scene) =>
        rules.on(const FaceLanded(), scene).effects;

    test('with no held session is an ordinary one', () {
      expect(landing(const LockRules(), scene()), [LockEffect.landFront]);
    });

    test('of the Clock face pauses a held session', () {
      expect(landing(held(), scene()), [LockEffect.pause]);
    });

    test('of a break face pauses a held session', () {
      expect(landing(held(), scene(front: rest)), [LockEffect.pause]);
    });

    test('of another focus face changes nothing', () {
      expect(landing(held(), scene(front: otherFocus)), isEmpty);
    });

    test('of its own face resumes what a landing paused', () {
      final away = held().on(const FaceLanded(), scene()).rules;
      final back = scene(timer: TimerPaused(paused), front: focus);
      final (:rules, :effects) = away.on(const FaceLanded(), back);
      expect(effects, [LockEffect.resume]);
      // Paused by the user from here on, so landing again leaves it.
      expect(landing(rules, back), isEmpty);
    });

    test("of its own face leaves the user's pause alone", () {
      final away = held()
          .on(const FaceLanded(), scene(timer: TimerPaused(paused)))
          .rules;
      expect(
        landing(away, scene(timer: TimerPaused(paused), front: focus)),
        isEmpty,
      );
    });

    test("of a second face away keeps the first one's pause", () {
      final away = held()
          .on(const FaceLanded(), scene())
          .rules
          .on(
            const FaceLanded(),
            scene(timer: TimerPaused(paused), front: rest),
          )
          .rules;
      expect(landing(away, scene(timer: TimerPaused(paused), front: focus)), [
        LockEffect.resume,
      ]);
    });

    test('stops a session whose repeat lock is not confirmed', () {
      expect(landing(held(), scene(isLockPending: true)), [
        LockEffect.landFront,
      ]);
    });

    test('stops the session after the one that was held', () {
      expect(landing(held(), scene(timer: TimerRunning(next))), [
        LockEffect.landFront,
      ]);
    });
  });

  group('an answer', () {
    test('that a lock failed only makes a session on its own face plain', () {
      final (:rules, :effects) = const LockRules().on(
        LockAnswered(session, holds: false),
        scene(front: focus),
      );
      expect(effects, isEmpty);
      expect(rules.toLock(scene(front: focus)), isNull);
      expect(rules.isNotLocked(scene(front: focus)), isTrue);
    });

    test('that a lock failed lands another face in front', () {
      final (:rules, :effects) = held().on(
        LockAnswered(session, holds: false),
        scene(),
      );
      expect(effects, [LockEffect.landFront]);
      expect(rules.isAway(scene()), isFalse);
    });

    test('about another session changes nothing', () {
      final (:rules, :effects) = held().on(
        LockAnswered(next, holds: false),
        scene(),
      );
      expect(effects, isEmpty);
      expect(rules.isAway(scene()), isTrue);
    });

    test('that a lock took hold leaves a plain session plain', () {
      final rules = held()
          .on(const Unpinned(), scene(front: focus))
          .rules
          .on(LockAnswered(session, holds: true), scene(front: focus))
          .rules;
      expect(rules.isAway(scene()), isFalse);
      expect(rules.toLock(scene(front: focus)), isNull);
    });

    test('counts for a face arming in the background', () {
      final arming = TimerArming(face: focus, since: start);
      final away = scene(timer: arming, front: focus, inBackground: true);
      final (:rules, :effects) = const LockRules().on(
        LockAnswered(arming.start(), holds: false),
        away,
      );
      expect(effects, isEmpty);
      expect(rules.toLock(away), isNull);
    });
  });

  group('unpinning', () {
    test('escapes a held session, which goes on as a plain one', () {
      final (:rules, :effects) = held().on(
        const Unpinned(),
        scene(front: focus),
      );
      expect(effects, [LockEffect.logEscape]);
      expect(rules.wasEscaped(session), isTrue);
      expect(rules.wasEscaped(next), isFalse);
      expect(rules.toLock(scene(front: focus)), isNull);
      expect(rules.isNotLocked(scene(front: focus)), isFalse);
    });

    test('while away logs the escape, then lands the front face', () {
      expect(held().on(const Unpinned(), scene()).effects, [
        LockEffect.logEscape,
        LockEffect.landFront,
      ]);
    });

    test('before the lock is confirmed is no escape', () {
      final (:rules, :effects) = const LockRules().on(
        const Unpinned(),
        scene(front: focus, isLockPending: true),
      );
      expect(effects, isEmpty);
      expect(rules.wasEscaped(session), isFalse);
      expect(rules.toLock(scene(front: focus)), isNull);
    });

    test('escapes the session after an escaped one in its turn', () {
      final later = scene(timer: TimerRunning(next), front: focus);
      final rules = held()
          .on(const Unpinned(), scene(front: focus))
          .rules
          .on(LockAnswered(next, holds: true), later)
          .rules;
      expect(rules.on(const Unpinned(), later).effects, [LockEffect.logEscape]);
    });
  });

  group('turning Focus lock', () {
    test('off right after an unpin keeps the one escape', () {
      final escaped = held().on(const Unpinned(), scene(front: focus)).rules;
      final (:rules, :effects) = escaped.on(
        const LockTurnedOff(),
        scene(front: focus, isOn: false),
      );
      expect(effects, isEmpty);
      expect(rules.wasEscaped(session), isTrue);
    });

    test('off and on locks an escaped session again, logged only once', () {
      var rules = held()
          .on(const Unpinned(), scene(front: focus))
          .rules
          .on(const LockTurnedOff(), scene(front: focus, isOn: false))
          .rules
          .on(const LockTurnedOn(), scene(front: focus))
          .rules;
      expect(rules.toLock(scene(front: focus)), session);
      expect(rules.isAway(scene()), isFalse);

      rules = rules
          .on(LockAnswered(session, holds: true), scene(front: focus))
          .rules;
      expect(rules.isAway(scene()), isTrue);
      expect(rules.on(const Unpinned(), scene(front: focus)).effects, isEmpty);
    });

    test('off with no session under way changes nothing', () {
      final arming = TimerArming(face: focus, since: start);
      final (:rules, :effects) = const LockRules().on(
        const LockTurnedOff(),
        scene(timer: arming, front: focus, isOn: false, inBackground: true),
      );
      expect(effects, isEmpty);
      expect(
        rules.toLock(scene(timer: arming, front: focus, inBackground: true)),
        arming.start(),
      );
    });

    test('off while away lands the front face', () {
      expect(held().on(const LockTurnedOff(), scene(isOn: false)).effects, [
        LockEffect.landFront,
      ]);
    });
  });

  group('toLock', () {
    test('is the running focus session', () {
      expect(const LockRules().toLock(scene(front: focus)), session);
    });

    test('is nothing while off, paused or on a break', () {
      const rules = LockRules();
      final onBreak = TimerRunning(Session.start(rest, at: start));
      expect(rules.toLock(scene(front: focus, isOn: false)), isNull);
      expect(
        rules.toLock(scene(timer: TimerPaused(paused), front: focus)),
        isNull,
      );
      expect(rules.toLock(scene(timer: onBreak, front: rest)), isNull);
    });

    test('is the session of a face arming in the background, unless the '
        'platform pins', () {
      const rules = LockRules();
      final arming = TimerArming(face: focus, since: start);
      expect(rules.toLock(scene(timer: arming, front: focus)), isNull);
      expect(
        rules.toLock(scene(timer: arming, front: focus, inBackground: true)),
        arming.start(),
      );
      expect(
        rules.toLock(
          scene(timer: arming, front: focus, inBackground: true, pinsApp: true),
        ),
        isNull,
      );
    });
  });

  test('a held session is away behind any other face', () {
    final rules = held();
    expect(rules.isAway(scene(front: focus)), isFalse);
    expect(rules.isAway(scene()), isTrue);
    expect(rules.isAway(scene(front: otherFocus)), isTrue);
    expect(rules.isAway(scene(isOn: false)), isFalse);
  });

  test('an overdue lock is said only while the session runs', () {
    const rules = LockRules();
    expect(rules.isNotLocked(scene(front: focus)), isFalse);
    expect(rules.isNotLocked(scene(front: focus, isLockOverdue: true)), isTrue);
    expect(
      rules.isNotLocked(
        scene(timer: TimerPaused(paused), front: focus, isLockOverdue: true),
      ),
      isFalse,
    );
    expect(
      rules.isNotLocked(scene(front: focus, isOn: false, isLockOverdue: true)),
      isFalse,
    );
  });
}
