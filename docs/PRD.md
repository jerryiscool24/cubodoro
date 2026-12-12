# Cubodoro: Product Requirements Document

Dec 12, 2026 · Jerry

## Overview

Cubodoro is a Flutter Pomodoro timer for iOS and Android in which the whole interface is one 3D cube, seen straight on. You flip the cube to choose a timer, and the face toward you is the one that runs.

**Problem.** Most Pomodoro apps are a number and a Start button. Picking a session takes taps through menus, and nothing about the app feels like a ritual. Physical flip timers such as the Llano TK3 show that turning an object to start focusing is satisfying and fast, but they cost money and sit on one desk.

**Vision.** Cubodoro should feel like a real object in your hand: weighty, bouncy and satisfying to flip. One swipe picks the session, the face counts down in place, and the cube nudges you into the next break on its own.

**Approach.** The cube is built from six ordinary Flutter widgets turned in 3D with `Matrix4`, with no 3D engine. This keeps every face live and sharp. The bouncy feel of a hand-made animation is recreated in code with spring physics. A real 3D model and a pre-made Rive animation were considered and rejected: the model makes text soft and the app heavy, and the animation freezes the faces.

## Goals, non-goals and anti-goals

Version 1 ships a complete, polished Pomodoro loop on one screen; everything that does not serve that loop waits.

**Goals (v1)**

- Pick and start any session with one swipe, with no menus.
- Run the full Pomodoro cycle (focus, short break, long break) with no taps when auto cycle is on.
- Make every flip feel physical: finger-following drag, spring snap, haptic tick.
- Keep time exactly, even when the app is backgrounded or the phone is locked.
- Let users customise the five duration faces.
- Show daily progress toward a goal on the Clock face.

**Non-goals (later versions)**

- Focus sounds and ambient noise
- Stats history screens, streaks and heat-maps
- Home-screen widgets and the iOS Live Activity
- Face-down to pause (motion sensor)
- Strict mode and Do Not Disturb control
- Cube skins and themes beyond the default
- Accounts, sync and any backend

**Anti-goals (failure even if it works)**

- The flip drops below 60 fps or lags behind the finger.
- Any face lands sideways or upside down.
- The timer drifts or loses time after backgrounding.
- Text looks blurry at any size.
- The app needs a network connection or collects personal data.

## Target users and use cases

The primary user is a knowledge worker or student who already uses the Pomodoro technique, or wants to, and is put off by cluttered timer apps.

| Use case | What the user does | What Cubodoro does |
| --- | --- | --- |
| Start a focus session | Swipes to the 25 face | Arms for 1.5 s, then counts down on that face |
| Take a break | Does nothing | When 25 ends, chimes, vibrates and rolls itself to 5 |
| Long break | Does nothing | After every 4th focus round, rolls to 15 |
| Stop early | Flips to the Clock face | Stops the timer and cancels the scheduled alert |
| Change a duration | Long-presses a face | Flips the face over to show its settings |
| Check progress | Looks at the Clock face | Shows today's Pomodoro dots against the daily goal |
| Work with the app closed | Locks the phone | Keeps time; a notification fires when the session ends |

## Functional requirements (v1)

Ten requirements make up v1; each is done only when its acceptance criteria pass on both a real iPhone and a real Android phone.

| ID | Requirement | Acceptance criteria |
| --- | --- | --- |
| FR-1 | **Cube with six faces.** Clock plus five duration faces, default 5, 15, 25, 45, 60 min. | Six faces render; a fresh install shows the Clock face first; durations come from settings. |
| FR-2 | **Swipe to flip.** Up, down, left, right. The cube follows the finger while dragging. | Release past 30% of a quarter-turn, or a fast fling, flips; otherwise it springs back. Only one flip at a time. |
| FR-3 | **Front face is active.** The face toward the user is the selected one. | The active face is computed from the cube's orientation, never stored separately. |
| FR-4 | **Always upright.** Faces land readable. | After any sequence of 1,000 random flips, the landed face's up direction equals screen up (unit-tested). |
| FR-5 | **Arm then start.** Landing on a duration arms it; the countdown starts after 1.5 s. | Flipping away within 1.5 s cancels without starting; status reads "starting" during the arm. |
| FR-6 | **Live countdown.** MM:SS in seven-segment digits inside a 24-segment ring that drains. | Digits update every second; the ring drains continuously; remaining time is derived from `endsAt`. |
| FR-7 | **Stop on Clock face.** Flipping to the Clock face stops a running session. | Session marked incomplete, scheduled notification cancelled, ring cleared. |
| FR-8 | **Auto cycle.** On by default. After a focus round the cube rolls to 5; after every 4th, to 15. | Toggle in settings; the auto-roll uses the same flip animation; the break arms and starts like a manual flip. |
| FR-9 | **Custom faces.** Long-press a duration face to edit minutes (1 to 120), label (max 16 characters) and ring colour. | Changes persist across restarts; the Clock face cannot be edited or removed. |
| FR-10 | **Finish alerts and daily goal.** A chime plus distinct vibrations for focus-over and break-over; a local notification at `endsAt`; a daily goal (default 8) shown as dots on the Clock face. | The alert fires with the app backgrounded or the phone locked; counts reset at local midnight; only completed focus rounds count. |

**Which faces are focus and which are breaks.** By default 25, 45 and 60 are focus faces and 5 and 15 are break faces. Each face stores a `kind` (focus or break) that the user can change in the face editor.

## Interaction and animation spec

The cube is viewed straight on and moves only when the user flips it or the timer rolls it; every motion respects the device's Reduce Motion setting.

| Moment | Motion | Timing |
| --- | --- | --- |
| Drag | Cube rotates 1:1 with the finger, capped at 90°; face brightness follows the angle | Live |
| Release | Spring snap to the nearest face with a slight overshoot and settle | About 450 ms (stiffness \~300, damping ratio \~0.6) |
| Land | Squash-and-stretch (scale 1.04 / 0.96 and back) plus a light haptic tick | 160 ms |
| Arm | Ring segments light up quickly around the face; "starting" text fades out | 1.5 s |
| Countdown | Ring drains smoothly per frame; the leading segment glows and pulses gently | Continuous, 1.2 s pulse |
| Last 60 s | Ring shifts to warm red and orange; digits pulse once per second | 1 s |
| Finish | Ring bursts and refills; cube hops; then auto-rolls to the break face if auto cycle is on | 600 ms, then a flip |
| Edit face | Face flips over on its own axis to show settings, then flips back on save | 350 ms each way |
| Reduce Motion on | No overshoot, squash or hop; simple eased flips; no pulsing | 250 ms flips |

**Gesture rules**

- Direction is locked to the dominant axis once the finger has moved 12 logical px.
- Swipes are ignored during the 450 ms snap; one flip completes before the next starts.
- Tapping the active duration face while it runs pauses and resumes; tapping while paused resumes.
- Long-press (500 ms) on a duration face opens the editor; a long-press on the Clock face opens app settings.

## Non-functional requirements

The app must run at 60 fps on mid-range phones from 2021 on, work fully offline, and pass basic accessibility checks.

| Area | Requirement |
| --- | --- |
| Platforms | iOS 15+ (see deviation note below; originally iOS 13+) and Android 7.0+ (minSdk 24); portrait phone layout first; tablets scale the cube |
| Performance | 60 fps during drag and snap on a Pixel 6a / iPhone 11 class device; no frame over 16 ms in DevTools; cold start under 2 s |
| Timing accuracy | Remaining time within ±1 s of wall-clock after backgrounding for any length of time |
| Battery | No timers or animation tickers while the app is backgrounded; notifications only |
| App size | Release build under 15 MB on Android (per ABI) |
| Offline and privacy | No network access, no analytics, no accounts; all data stays on the device |
| Accessibility | Semantics label per face ("25 minute focus, 24 minutes 13 seconds left"); flip actions exposed as screen-reader custom actions; text scales with system settings on the editor and settings screens; colour is never the only signal |
| Permissions | Notifications requested on first session start, not at launch; exact-alarm permission handled on Android 12+, with a fallback to inexact alarms |

> **Deviation (M0, Dec 2026):** the original requirement was iOS 13+. Flutter 3.50.2, the pinned toolchain, ships an engine (`Flutter.framework`) with a minimum OS of iOS 15.0, so iOS 13 and 14 cannot be targeted. The minimum supported iOS version is therefore **iOS 15**. Android stays at 7.0+ (minSdk 24).
| Localisation | Strings in ARB files from day one; English for v1 |

## Technical architecture

Cubodoro follows the Flutter team's recommended MVVM architecture: a UI layer of views and view models, and a data layer of repositories and services, with data flowing one way ([Flutter app architecture guide](https://docs.flutter.dev/app-architecture/guide)).

**Layers**

- **Views** (widgets): draw state and forward gestures. No logic, no direct service calls.
- **View models** (`ChangeNotifier`): hold screen state, run the timer state machine, expose commands.
- **Repositories**: the single source of truth for faces, settings and daily stats; return immutable models.
- **Services**: thin wrappers around the platform: notifications, alerts (chime and haptics), key-value storage, clock.
- **Domain**: plain Dart models and the cube orientation math, with no Flutter imports, fully unit-tested.

**Diagram: Cubodoro layers (4 layers plus domain).** Data flows up from services to views; events flow down.

```
+-----------------------------------------------------------+
| Views         Widgets: draw state and forward gestures;    |
|               no logic                                     |
+-----------------------------------------------------------+
      ^ data                               | events
+-----------------------------------------------------------+     +-----------------------+
| View models   ChangeNotifier: screen state and the timer   | - - | Domain                |
|               state machine                                |     | Models and cube math  |
+-----------------------------------------------------------+     | No Flutter imports    |
      ^ data                               | events              | Used by view models   |
+-----------------------------------------------------------+     | and repositories      |
| Repositories  Faces, settings, stats: the single source    | - - |                       |
|               of truth                                     |     +-----------------------+
+-----------------------------------------------------------+
      ^ data                               | events
+-----------------------------------------------------------+
| Services      Notifications, chime and haptics, storage,   |
|               clock                                        |
+-----------------------------------------------------------+
```

The view model is the hub: it is the only layer the cube widgets talk to, and the only one that combines repositories with the domain math.

**Key technical decisions**

- Cube = a `Stack` of six face widgets placed with `Matrix4`; a perspective entry of 0.0012 for depth; faces depth-sorted each frame and back faces skipped.
- Orientation stored as a 3×3 rotation matrix of integers after each snap (no drift); the active face is the one whose normal points most toward the viewer.
- Upright fix: before a flip lands, the incoming face's content is rotated by a multiple of 90° so its up matches screen up.
- Snap uses `SpringSimulation`; squash uses a short scale tween; both are driven by one `AnimationController`.
- Face art is drawn by `CustomPainter`s (seven-segment digits, segment ring): sharp at any size, no font files.
- The timer is timestamp-based: a session stores `startedAt`, `endsAt` and `pausedRemaining`; the UI ticker only repaints.
- An injectable `Clock` service lets tests control time.
- Dependency injection with `provider`; state with `ChangeNotifier`. No other state library.

**Packages (pinned in pubspec.lock)**

| Package | Purpose |
| --- | --- |
| material\_ui | Material widgets; Flutter 3.47+ deprecates `package:flutter/material.dart` in favour of it |
| provider | Dependency injection |
| shared\_preferences | Faces, settings, daily counts |
| flutter\_local\_notifications + timezone | Finish alert while backgrounded |
| audioplayers | Chime |
| very\_good\_analysis (dev) | Lint rules |
| mocktail (dev) | Test fakes |

**Folder structure**

```
lib/
  main.dart
  config/dependencies.dart          # provider setup
  data/
    repositories/faces_repository.dart
    repositories/settings_repository.dart
    repositories/stats_repository.dart
    services/notification_service.dart
    services/alert_service.dart       # chime + haptics
    services/prefs_service.dart
    services/clock.dart
    services/system_clock.dart
  domain/
    models/face.dart
    models/session.dart
    models/settings.dart
    cube/cube_orientation.dart        # pure math
  ui/
    core/cubodoro_app.dart          # root widget
    core/theme.dart
    core/painters/seven_segment_painter.dart
    core/painters/segment_ring_painter.dart
    cube/view_models/cube_view_model.dart
    cube/widgets/cube_view.dart
    cube/widgets/face_widget.dart
    cube/widgets/clock_face.dart
    face_editor/view_models/face_editor_view_model.dart
    face_editor/widgets/face_editor_sheet.dart
    settings/view_models/settings_view_model.dart
    settings/widgets/settings_sheet.dart
  l10n/app_en.arb
assets/sounds/
test/                               # mirrors lib/
integration_test/
docs/superpowers/specs/
```

## Code standards and rules

Every change must pass `flutter analyze` with zero warnings under very\_good\_analysis, be formatted with `dart format`, and follow the rules below; a reviewer may block a merge on any of them.

**Architecture rules**

1. Widgets never call services or repositories directly; they talk only to their view model.
2. View models never import `package:flutter/material.dart` widgets; they expose state and commands only.
3. `domain/` has no Flutter imports at all, so it runs in plain Dart tests.
4. Repositories return immutable models; nothing outside a repository writes to storage.
5. Dependencies are injected through constructors and wired in `config/dependencies.dart`; no singletons, no `get_it`, no global state.
6. Time comes only from the `Clock` service; `DateTime.now()` is banned outside it.
7. Data flows one way: service → repository → view model → view. Events flow back as method calls.

**Dart style**

- Files `snake_case.dart`, one public class per file, file named after the class.
- Classes `UpperCamelCase`, members `lowerCamelCase`, private members prefixed `_`.
- Models are `final` classes with `const` constructors, `copyWith`, `==` and `hashCode` (hand-written or `equatable`); no mutable fields.
- Prefer `sealed` classes and `switch` expressions for state (for example `TimerState`: idle, arming, running, paused, finished).
- No `dynamic`; no `!` null-assertion without a comment explaining why it is safe.
- Functions under 40 lines; files under 300 lines. Split when exceeded.
- Public APIs get `///` doc comments; comments explain why, not what.
- No magic numbers: animation timings, sizes and colours live in `ui/core/theme.dart` or a named constant.
- Errors from platform services are caught in the service, logged and turned into a typed result; the UI never sees a raw exception.

**Flutter widget rules**

- Use `const` constructors wherever possible.
- Keep `build()` methods short; extract sub-widgets as classes, not helper methods that return widgets.
- Wrap the cube in a `RepaintBoundary`; the countdown repaints only its painter, not the whole tree.
- Painters implement `shouldRepaint` precisely.
- No `setState` in screens owned by a view model; use `ListenableBuilder` or `Consumer` scoped as tightly as possible.
- Every animation checks `MediaQuery.disableAnimationsOf(context)` for Reduce Motion.
- Every interactive widget has a `Semantics` label; tap targets at least 48×48.
- All user-facing strings come from ARB files; no hard-coded text in widgets.

**Dependencies**

- Add a package only when it saves real work and is maintained (published in the last 12 months, verified publisher or high pub points).
- New packages are proposed in the pull request description with the reason.
- `pubspec.lock` is committed; versions are bumped deliberately, never with blind `pub upgrade` in a feature branch.

## Testing strategy and quality gates

Logic is proven by fast unit tests, the cube and faces by widget and golden tests, and the main flows by a few integration tests; CI blocks any merge that fails.

| Level | What it covers | Tools | Target |
| --- | --- | --- | --- |
| Unit | Cube orientation, upright fix, active face, timer state machine, auto cycle, daily reset, repositories | `test`, `mocktail`, fake `Clock` | 90%+ line coverage of `domain/` and view models |
| Widget | Face widgets, gestures (drag, fling, spring back), editor sheet, semantics labels | `flutter_test` | Every widget with interaction |
| Golden | Each face in idle, arming, running, last-60s states; light and dark | `matchesGoldenFile` | Run on one pinned OS in CI |
| Integration | Flip to 25 → countdown → finish → auto-roll to 5; background and resume keeps time | `integration_test` | Run before each release |
| Manual | Feel of the flip, haptics, chime, notifications on real devices | Checklist in `docs/qa-checklist.md` | Before each release |

**Rules**

- Write the test first for every bug fix: a failing test that reproduces it, then the fix.
- The upright property gets a randomised test: 1,000 random flip sequences, every landing upright.
- Timer tests never sleep; they advance the fake `Clock`.
- Golden files are updated only in a dedicated commit with before and after screenshots in the pull request.

**Definition of done (every pull request)**

Every pull request completes the definition-of-done checklist in
[`.github/pull_request_template.md`](../.github/pull_request_template.md), which is its single source.

## Git workflow, CI and release

`main` is always releasable; all work happens on short-lived branches merged by pull request after CI passes.

**Branches and commits**

- Branch names: `feat/cube-flip`, `fix/upright-after-down-swipe`, `chore/bump-flutter`, `docs/prd`.
- Commits follow Conventional Commits: `feat(cube): spring snap on release`, `fix(timer): keep time after resume`.
- Pull requests stay small (under \~400 changed lines) and are squash-merged.
- The design doc and this PRD live in `docs/` (no separate design doc exists yet; see `docs/README.md`); changes to requirements go through a pull request too.

**CI (GitHub Actions, every push and pull request)**

1. Set up the pinned Flutter version (from `.fvmrc` or the workflow).
2. `flutter pub get`
3. `dart format --set-exit-if-changed .`
4. `flutter analyze`
5. `flutter test --coverage`, with golden tests
6. Build a debug APK to catch Android build breaks

**Release**

- Version follows semantic versioning in `pubspec.yaml` (`1.0.0+1`); tag `v1.0.0` on release.
- Android: signed App Bundle to Play Console internal testing, then production.
- iOS: archive to TestFlight, then App Store.
- Each release gets a `CHANGELOG.md` entry and passes the manual QA checklist.

## Milestones

Version 1 is built in five milestones, each ending in something runnable on a phone; durations are not yet set.

1. **M0 Setup:** repo, Flutter project, lints, CI, folder skeleton, design doc and PRD committed.
2. **M1 The cube:** orientation math with tests, six static faces, drag-follow, spring snap, upright fix, squash and haptics. Exit: flips feel right at 60 fps on a real device.
3. **M2 The timer:** seven-segment and ring painters, arm-then-start, live countdown, stop on Clock face, timestamp-based session, local notification, chime and vibrations.
4. **M3 The Pomodoro loop:** auto cycle, daily dots and goal, face editor, settings sheet, persistence.
5. **M4 Polish and release:** last-60s and finish animations, Reduce Motion, semantics, golden and integration tests, store assets, TestFlight and Play internal testing.

## Success metrics

There are no analytics, so v1 is judged on measurable quality bars plus feedback from testers.

| Metric | Target | How it is measured |
| --- | --- | --- |
| Flip smoothness | 0 janky frames during 20 consecutive flips | Flutter DevTools performance overlay on a mid-range device |
| Timing accuracy | ±1 s after 30 min backgrounded | Integration test plus manual check |
| Upright landing | 100% of landings | Randomised unit test |
| Crash-free sessions | 99.5%+ | Play Console and App Store Connect crash reports |
| Tester sentiment | 8 of 10 testers say flipping "feels good" | Short survey in TestFlight and Play internal testing |
| Store rating | 4.5+ after the first 50 ratings | Store listings |

## Assumptions, open questions and roadmap

**Assumptions**

- Both iOS and Android ship at v1.
- The cube is always shown straight on; there is no tilted 3/4 view.
- Default durations are 5, 15, 25, 45 and 60 minutes, with auto cycle on.
- The app is free with no ads for v1.

**Open questions**

- [ ] Final app name and bundle ID (working name Cubodoro).
- [ ] Is a paused session kept if the app is killed, or discarded?
- [ ] Should the daily goal count only 25+ minute focus faces, or every focus face?
- [ ] Chime sound: licensed asset or custom-made?
- [ ] Is the long break after 4 rounds configurable in v1, or fixed?

**Roadmap after v1**

1. Focus sounds and a stats screen with streaks and a heat-map.
2. Home-screen widgets, the iOS Live Activity and an Android ongoing-countdown notification.
3. Face-down to pause, cube skins, and strict mode (Android first).
