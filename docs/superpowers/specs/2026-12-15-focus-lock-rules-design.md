# Focus lock rules module: design

Status: approved 2026-12-15. Size: a small change.

## Intent

Put every rule about what Focus lock does to a session in one pure module, so a rule can be read,
changed and tested in one place. Today `LockedFocus` works the rules out from four fields mixed
with listeners and streams, and `SessionEndings` keeps a fifth. They can only be tested through
the whole `CubeViewModel`, and several recent fixes were to how these rules interact.

(The reason is our reading of the code and its history, not something the maintainer stated.)

## Goals

- One module under `lib/domain/` decides; `LockedFocus` carries out.
- Each rule is testable as plain Dart: no widgets, storage or fake time.
- An escape is remembered in one place.
- No rule depends on the order in which streams and listeners fire.

## Non-goals

- Any change to what users see, hear or have logged.
- Changes to `SessionLock`, `HoldToEnd`, `FocusLockSetting`, `TimerController` or native code.
- The `CubeViewModel` constructor cleanup and the long-break count.

It fails, even if it works, if the module keeps its own copy of the timer's state.

## Approaches

- **A. Rules module (picked).** An event and the current scene go in; the new state and what to do
  come out. It costs a few small types.
- **B. Status only.** One record replaces the timestamps and the decisions stay in `LockedFocus`.
  The smallest change, but the rules can still only be tested through the view model.
- **C. In the timer.** `TimerController` decides whether a flip stops a session. Least for callers
  to learn, but it teaches the timer about faces in front, pinning and permissions.

## Interface

In `lib/domain/focus_lock/`:

```dart
@immutable
final class LockRules {
  const new(); // Nothing known about any session.

  ({LockRules rules, List<LockEffect> effects}) on(LockChange change, LockScene scene);

  Session? toLock(LockScene scene);
  bool isAway(LockScene scene);
  bool isNotLocked(LockScene scene);
  bool wasEscaped(Session session);
}
```

The approved sketch called this `FocusHold`. It is renamed because "hold" already means the
3-second press that ends a session (`HoldToEnd`, `holdStart`).

**`LockChange`** (sealed): `FaceLanded`, `LockAnswered(session, holds)`, `Unpinned`,
`LockTurnedOn`, `LockTurnedOff`.

**`LockScene`**, read afresh for every call and never stored:

| Field | Meaning |
|---|---|
| `timer` | The `TimerState` |
| `front` | The `Face` in front, or null for the Clock face |
| `isOn` | Focus lock is on |
| `inBackground` | The app is not in front |
| `pinsApp` | The platform pins the app |
| `isLockPending`, `isLockOverdue` | From `SessionLock` |

**`LockEffect`** (enum), carried out in list order: `logEscape`, `pause`, `resume`, `landFront`
(the face in front lands as if there were no lock: any session stops and the face arms).

### What it remembers

One record, for one session, identified by `startedAt`:

- its standing: waiting, held, or plain, and if plain, whether because its lock failed;
- whether a landing paused it, as opposed to the user;
- whether it was escaped. This is separate from the standing, because an escaped session can be
  locked again by turning Focus lock off and on.

A record about another session counts as no record. The record is replaced only when a change
concerns a new session.

## Rules

A session is **under way** when running or paused. It is **held** when it is under way, Focus lock
is on, its standing is held and no lock is pending. It is **away** when held with another face in
front.

| Change | When | New state | Effects |
|---|---|---|---|
| `FaceLanded` | No held session | Unchanged | `landFront` |
| | Its own face, paused by a landing | No longer paused by a landing | `resume` |
| | Its own face otherwise | Unchanged | None |
| | Clock or break face, running | Paused by a landing | `pause` |
| | Clock or break face, already paused | Unchanged | None |
| | Another focus face | Unchanged | None |
| `LockAnswered` | About neither the session under way nor the one a face arming in the background will start | Unchanged | None |
| | Took hold | Held, unless plain | None |
| | Failed | Plain, lock failed | `landFront` if another face is in front |
| `Unpinned` | Held | Plain, escaped | `logEscape` unless escaped before, then as above |
| | Under way, not held | Plain | `landFront` if another face is in front |
| `LockTurnedOff` | Under way | Plain | `landFront` if another face is in front |
| `LockTurnedOn` | Plain | Waiting | None |
| Any other | | Unchanged | None |

"If another face is in front" applies only to a session under way, not to a face still arming.

- **`toLock`**: the running session, if Focus lock is on, its face is a focus face and it isn't
  plain. A face still arming counts as its session when the app is in the background and the
  platform doesn't pin.
- **`isNotLocked`**: a session is running with Focus lock on, and the lock is overdue or failed.

## Around the module

**`LockedFocus`** builds the scene, stores the new rules *before* carrying out any effect, then
calls `SessionLock.follow(toLock)` and notifies. It also follows `toLock` on timer and lifecycle
changes, as now. If `pause` finds that the session just ran out, it lands the front face instead;
only the timer can know that. It still owns `canEnd` and the finger's hold.

`landOn` becomes `landed()` and returns nothing: landing the front face is an effect, so `CubeViewModel` passes every
landing on and no longer arms faces itself. The members widgets use are unchanged.

**`SessionEndings`** drops `_escapedSince` and asks `LockedFocus.wasEscaped(session)`. On `escaped`
it logs the interruption directly, without that check: the rules already fired it once only, and
by then they count the session as escaped. The `escaped` stream stays synchronous, so that the
record gets the time of the escape, but no longer so that the escape is logged before the stop.

## Tests

- New tests in `test/domain/focus_lock/` cover every row of the table and each query, including:
  escape, off, on, second unpin; a repeat lock left pending; a failed lock while away; and a lock
  answered for an arming face in the background.
- The existing Focus lock tests at the view model and widget level must pass **unedited**. They
  prove behaviour did not change. Pruning any that the new tests make redundant is a later change.

## Left to the builder

Private names, how the types are split into files, and whether this lands as one pull request or
two (the module, then its use) to stay near 400 changed lines.
