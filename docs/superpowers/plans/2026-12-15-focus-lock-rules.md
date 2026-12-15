# Focus lock rules Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move every rule about what Focus lock does to a session into one pure module, `LockRules`, with no change in behaviour.

**Architecture:** `LockRules` is an immutable value: a change and the current scene go in, the next rules and a list of effects come out. `LockedFocus` builds the scene, carries out the effects and drives `SessionLock`. `SessionEndings` asks whether a session was escaped instead of remembering it.

**Tech Stack:** Dart, Flutter, flutter_test, very_good_analysis.

**Spec:** `docs/superpowers/specs/2026-12-15-focus-lock-rules-design.md`. Its Rules table is the source of truth for Task 1.

## Global Constraints

- No change to what users see, hear or have logged.
- Every existing test passes **unedited**. If one needs changing, stop and ask the maintainer.
- `SessionLock`, `HoldToEnd`, `FocusLockSetting`, `TimerController` and native code don't change.
- Nothing under `lib/domain/` imports Flutter; use `package:meta/meta.dart` for `@immutable`.
- `LockRules` never stores the timer's state or a `LockScene`.
- Follow the code around you: constructors are declared `new(...)`, and public members have doc comments.
- `lib/l10n/app_localizations*.dart` is generated and gitignored. In a fresh checkout run `flutter gen-l10n` first, or most tests fail to load.
- Baseline for `flutter test test/domain test/architecture test/ui/cube`: 508 passed, 24 skipped (goldens run only on Linux).

## Review Focus

1. A session runs out at the moment the Clock face lands: it is completed, not paused. (Task 2)
2. Permission is revoked, or Focus lock turned off, right after an unpin: still one interruption. (Task 1)
3. Focus lock is turned off and on during a session: it is locked again, and held once confirmed. (Task 1)
4. A late "took hold" for a session that is already plain: it stays plain. (Task 1)
5. The session after an escaped one is escaped too: it gets its own interruption. (Task 1)

---

### Task 1: The rules module

**Files:**
- Create: `lib/domain/focus_lock/lock_rules.dart`, `lock_change.dart`, `lock_scene.dart`, `lock_effect.dart`
- Test: `test/domain/focus_lock/lock_rules_test.dart`

**Interfaces:**
- Consumes: `TimerState` and its cases, `Session` (`startedAt`, `face`, `isPaused`), `Face`, `FaceKind`.
- Produces:

```dart
enum LockEffect { logEscape, pause, resume, landFront }

sealed class LockChange { const new(); }
final class FaceLanded extends LockChange { const new(); }
final class LockAnswered extends LockChange {
  const new(this.session, {required this.holds});
  final Session session;
  final bool holds;
}
final class Unpinned extends LockChange { const new(); }
final class LockTurnedOn extends LockChange { const new(); }
final class LockTurnedOff extends LockChange { const new(); }

@immutable
final class LockScene {
  const new({
    required this.timer,
    required this.front,
    required this.isOn,
    required this.inBackground,
    required this.pinsApp,
    required this.isLockPending,
    required this.isLockOverdue,
  });
  final TimerState timer;
  final Face? front; // Null for the Clock face.
  final bool isOn, inBackground, pinsApp, isLockPending, isLockOverdue;
}

@immutable
final class LockRules {
  const new();
  ({LockRules rules, List<LockEffect> effects}) on(LockChange change, LockScene scene);
  Session? toLock(LockScene scene);
  bool isAway(LockScene scene);
  bool isNotLocked(LockScene scene);
  bool wasEscaped(Session session);
}
```

- [ ] **Step 1: Write the failing tests**

Set up with these, then one `test` per line below:

```dart
final start = DateTime(2026, 12, 12, 9);
final rest = Face.defaults[0];
final focus = Face.defaults[2];
final otherFocus = Face.defaults[3];
final session = Session.start(focus, at: start);
final next = Session.start(focus, at: start.add(const Duration(hours: 1)));
final paused = session.pauseAt(start.add(const Duration(minutes: 1)));

LockScene scene({
  TimerState? timer, // Defaults to TimerRunning(session).
  Face? front, // Null is the Clock face.
  bool isOn = true,
  bool inBackground = false,
  bool pinsApp = false,
  bool isLockPending = false,
  bool isLockOverdue = false,
}) => ...;

/// The rules once [session]'s lock took hold.
LockRules held() => const LockRules()
    .on(LockAnswered(session, holds: true), scene(front: focus)).rules;
```

Landing (`on(const FaceLanded(), ...)`), checking `effects`:

| Test | From | Scene | Effects |
|---|---|---|---|
| a landing with no held session is an ordinary one | `const LockRules()` | Clock face | `[landFront]` |
| the Clock face pauses a held session | `held()` | Clock face | `[pause]` |
| a break face pauses a held session | `held()` | `front: rest` | `[pause]` |
| another focus face changes nothing | `held()` | `front: otherFocus` | `[]` |
| its own face resumes what a landing paused | `held()` after the Clock face landed | `TimerPaused(paused)`, `front: focus` | `[resume]` |
| its own face leaves the user's pause alone | `held()` after the Clock face landed on `TimerPaused(paused)` | `TimerPaused(paused)`, `front: focus` | `[]` |
| a second face away keeps the landing's pause | `held()`, Clock face landed, then `rest` landed on `TimerPaused(paused)` | `TimerPaused(paused)`, `front: focus` | `[resume]` |
| an unconfirmed repeat lock doesn't hold it | `held()` | Clock face, `isLockPending: true` | `[landFront]` |
| the lock of one session doesn't hold the next | `held()` | `TimerRunning(next)`, Clock face | `[landFront]` |

Answers, unpinning and the setting:

```dart
test('a failed lock on its own face only makes it plain', () {
  final (:rules, :effects) = const LockRules()
      .on(LockAnswered(session, holds: false), scene(front: focus));
  expect(effects, isEmpty);
  expect(rules.toLock(scene(front: focus)), isNull);
  expect(rules.isNotLocked(scene(front: focus)), isTrue);
});

test('a failed lock with another face in front lands that face', () {
  final (:rules, :effects) =
      held().on(LockAnswered(session, holds: false), scene());
  expect(effects, [LockEffect.landFront]);
  expect(rules.isAway(scene()), isFalse);
});

test('an answer about another session changes nothing', () {
  final (:rules, :effects) =
      held().on(LockAnswered(next, holds: false), scene());
  expect(effects, isEmpty);
  expect(rules.isAway(scene()), isTrue);
});

test('a plain session stays plain when its lock takes hold late', () {
  final plain = held().on(const Unpinned(), scene(front: focus)).rules;
  final rules = plain
      .on(LockAnswered(session, holds: true), scene(front: focus)).rules;
  expect(rules.isAway(scene()), isFalse);
  expect(rules.toLock(scene(front: focus)), isNull);
});

test('a lock that fails for a face arming in the background counts', () {
  final arming = TimerArming(face: focus, since: start);
  final away = scene(timer: arming, front: focus, inBackground: true);
  final (:rules, :effects) = const LockRules()
      .on(LockAnswered(arming.start(), holds: false), away);
  expect(effects, isEmpty);
  expect(rules.toLock(away), isNull);
});

test('unpinning escapes a held session, which goes on as a plain one', () {
  final (:rules, :effects) = held().on(const Unpinned(), scene(front: focus));
  expect(effects, [LockEffect.logEscape]);
  expect(rules.wasEscaped(session), isTrue);
  expect(rules.wasEscaped(next), isFalse);
  expect(rules.toLock(scene(front: focus)), isNull);
  expect(rules.isNotLocked(scene(front: focus)), isFalse);
});

test('unpinning while away logs the escape, then lands the front face', () {
  expect(
    held().on(const Unpinned(), scene()).effects,
    [LockEffect.logEscape, LockEffect.landFront],
  );
});

test('unpinning before the lock is confirmed is no escape', () {
  final pending = scene(front: focus, isLockPending: true);
  final (:rules, :effects) = const LockRules().on(const Unpinned(), pending);
  expect(effects, isEmpty);
  expect(rules.wasEscaped(session), isFalse);
  expect(rules.toLock(scene(front: focus)), isNull);
});

test('turning off right after an unpin keeps the one escape', () {
  final off = scene(front: focus, isOn: false);
  final escaped = held().on(const Unpinned(), scene(front: focus)).rules;
  final (:rules, :effects) = escaped.on(const LockTurnedOff(), off);
  expect(effects, isEmpty);
  expect(rules.wasEscaped(session), isTrue);
});

test('off and on locks an escaped session again, logged once only', () {
  var rules = held().on(const Unpinned(), scene(front: focus)).rules;
  rules = rules
      .on(const LockTurnedOff(), scene(front: focus, isOn: false)).rules;
  rules = rules.on(const LockTurnedOn(), scene(front: focus)).rules;
  expect(rules.toLock(scene(front: focus)), session);
  expect(rules.isAway(scene()), isFalse);

  rules = rules
      .on(LockAnswered(session, holds: true), scene(front: focus)).rules;
  expect(rules.isAway(scene()), isTrue);
  expect(rules.on(const Unpinned(), scene(front: focus)).effects, isEmpty);
});

test('the session after an escaped one is escaped in its turn', () {
  final later = scene(timer: TimerRunning(next), front: focus);
  final rules = held()
      .on(const Unpinned(), scene(front: focus)).rules
      .on(LockAnswered(next, holds: true), later).rules;
  expect(rules.on(const Unpinned(), later).effects, [LockEffect.logEscape]);
});

test('turning off while away lands the front face', () {
  expect(
    held().on(const LockTurnedOff(), scene(isOn: false)).effects,
    [LockEffect.landFront],
  );
});
```

Queries, all from `const LockRules()` unless said:

| Test | Expectation |
|---|---|
| a running focus session is to be locked | `toLock(scene(front: focus))` is `session` |
| nothing is locked while off, paused or on a break | `toLock` is null with `isOn: false`; with `TimerPaused(paused)`; with a running session on `rest` |
| an arming focus face is locked only in the background, and not by pinning | for `TimerArming(face: focus, since: start)`: in front null; `inBackground` gives `arming.start()`; `inBackground` with `pinsApp` null |
| a held session is away behind any other face | `held().isAway` is false with `front: focus`, true for the Clock face and `otherFocus`, false with `isOn: false` |
| an overdue lock is said only while the session runs | `isNotLocked` with `isLockOverdue: true` is true running, false for `TimerPaused(paused)`, false with `isOn: false` |

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/domain/focus_lock`
Expected: FAIL to load, `lock_rules.dart` not found.

- [ ] **Step 3: Implement the four files**

Follow the spec's "What it remembers" and Rules table. `LockRules` holds one private record: the session's `startedAt`, its standing (waiting, held, plain, plain because the lock failed), whether a landing paused it, and whether it was escaped. Read the record through one private lookup that treats a record with another `startedAt` as absent. Switch exhaustively over `LockChange`, with no default case. Move the explanation of the rules from `LockedFocus`'s class comment to `LockRules`.

- [ ] **Step 4: Run the checks**

Run: `dart format . && flutter analyze && flutter test test/domain test/architecture`
Expected: no issues; all pass.

- [ ] **Step 5: Commit**

```bash
git add lib/domain/focus_lock test/domain/focus_lock
git commit -m "refactor(focus-lock): put the session rules in a pure module"
```

### Task 2: LockedFocus carries the rules out

**Files:**
- Modify: `lib/ui/cube/view_models/locked_focus.dart`, `lib/ui/cube/view_models/cube_view_model.dart:103-107`
- Test: create `test/ui/cube/view_models/cube_view_model_lock_race_test.dart`

**Interfaces:**
- Consumes: everything Task 1 produces.
- Produces, on `LockedFocus`: `void landed()` replacing `bool landOn(FaceSlot slot)`, and `bool wasEscaped(Session session)`. All other public members keep their signatures.

- [ ] **Step 1: Pin the run-out-while-landing case**

This passes on the old code too: it guards the refactor.

```dart
/// A locked focus session (#62) that runs out at the moment a face lands,
/// before the timer has noticed.
void main() {
  testFocusLock('a session that runs out as the Clock face lands is '
      'completed, not paused', (tester, app) async {
    await app.start(tester);
    await app.startFocus(tester);
    await tester.pump();

    // The turner notifies with the new face in front just before it lands.
    var ranOut = false;
    app.viewModel.addListener(() {
      if (ranOut || app.viewModel.activeFace != FaceSlot.clock) return;
      ranOut = true;
      expectSync(app.viewModel.timer, isA<TimerRunning>());
      app.clock.advance(const Duration(minutes: 25));
    });
    await app.flip(tester, FlipDirection.down);

    expect(ranOut, isTrue);
    expect(app.viewModel.timer, const TimerIdle());
    expect(app.lock.lockedUntil, isNull);
    final records = await app.records(tester);
    expect(records.single.outcome, SessionOutcome.completed);
  });
}
```

Run: `flutter test test/ui/cube/view_models/cube_view_model_lock_race_test.dart`
Expected: PASS.

- [ ] **Step 2: Rebuild `LockedFocus` on `LockRules`**

Replace `_heldSince`, `_plainSince`, `_lockFailed`, `_pausedAway`, `_held`, `_startedSession`, `_wanted` and `_release` with a `LockRules _rules` field and two private members:

- `LockScene get _scene`, built afresh from the timer, `_faces.faceIn(_activeFace)`, the setting, `_inBackground`, `_service.pinsApp` and `_lock`.
- `void _apply(LockChange change)`, in this order: get the result from `_rules.on(change, _scene)`; store the new rules; carry out the effects in order; `_follow()`; `notifyListeners()`. The rules must be stored first, because effects make the timer notify, which re-enters this class.

Effects: `logEscape` adds the session under way to `_escaped`; `resume` calls `_timer.togglePause()`; `landFront` calls `_timer.arm(_faces.faceIn(_activeFace))`; `pause` calls `_timer.togglePause()`, then does what `landFront` does if no session is under way any more.

Sources of changes:

| Where | Change |
|---|---|
| `landed()` | `FaceLanded()` |
| `SessionLock`'s `onAnswer` | `LockAnswered(session, holds: holds)` |
| `FocusLockEvent.unpinned` | `Unpinned()` |
| Setting went on | `LockTurnedOn()`, after subscribing to the events and `_lock.expectLeftover()` |
| Setting notifies while off | `LockTurnedOff()` |
| Setting notifies while still on | None, only `_follow()` |

`_follow()` becomes `_lock.follow(_rules.toLock(_scene))`. `isAway`, `isNotLocked` and `wasEscaped` ask `_rules`. `_onTimerChanged` cancels the finger's hold when `!isAway`, then follows. `canEnd`, `holdStart`, `holdCancel`, `endFocus`, `appLifecycleChanged` and `_checkOverdue` stay as they are. Keep `_escaped` synchronous.

- [ ] **Step 3: Pass every landing on**

In `CubeViewModel`, `_onLand` becomes `void _onLand(FaceSlot _) => lockedFocus.landed();`. Update its comment, and `LockedFocus`'s class comment to say that it carries out `LockRules`.

- [ ] **Step 4: Run the checks**

Run: `dart format . && flutter analyze && flutter test test/domain test/architecture test/ui`
Expected: no issues; all pass, with no existing test edited (`git diff --stat -- test` is empty).

- [ ] **Step 5: Commit**

```bash
git add lib/ui/cube/view_models test/ui/cube/view_models/cube_view_model_lock_race_test.dart
git commit -m "refactor(focus-lock): have LockedFocus carry out the rules"
```

### Task 3: SessionEndings asks about escapes

**Files:**
- Modify: `lib/ui/cube/view_models/session_endings.dart`, `lib/ui/cube/view_models/locked_focus.dart` (the `_escaped` controller)

**Interfaces:**
- Consumes: `LockedFocus.wasEscaped(Session session)` and `LockedFocus.escaped` from Task 2.
- Produces: nothing new.

No new test: `cube_view_model_unpin_test.dart` already covers an escape that then runs on, stops, runs out, is away, and is locked again.

- [ ] **Step 1: Drop the second record of escapes**

Keep the `lockedFocus` parameter as a private field. Remove `_escapedSince` and `_wasEscaped`; `_log` and `_onFinished` use `_lockedFocus.wasEscaped(session)`. `_onEscaped` must **not** go through `_log`: by then the rules count the session as escaped, so it would be skipped. It calls `_progress.record(SessionRecord.of(...))` directly with `SessionOutcome.interrupted` and `endedAt: _clock.now()`.

- [ ] **Step 2: Say why the escape stream is still synchronous**

In `LockedFocus`, keep `sync: true` on `_escaped`: `_onEscaped` reads the clock as the event arrives, so a later delivery would log the wrong end. Change its comment to say that.

- [ ] **Step 3: Run everything CI runs on Dart**

Run: `dart format --output=none --set-exit-if-changed . && flutter analyze && flutter test`
Expected: no changes, no issues, all pass. `git diff --stat main -- test` shows only new files.

- [ ] **Step 4: Commit**

```bash
git add lib/ui/cube/view_models
git commit -m "refactor(focus-lock): remember an escape in one place"
```
