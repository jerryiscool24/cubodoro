# Contributing

`main` is always releasable. All work happens on short-lived branches merged by pull request after
CI passes. The full rules are in [docs/PRD.md](docs/PRD.md) ("Code standards" and "Git workflow,
CI and release").

## Branch names

`<type>/<short-description>` in kebab-case, using the Conventional Commits type:

- `feat/cube-flip`
- `fix/upright-after-down-swipe`
- `chore/bump-flutter`
- `docs/prd`

## Commits

Follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):
`<type>(<scope>): <summary>`, for example:

- `feat(cube): spring snap on release`
- `fix(timer): keep time after resume`

Common types: `feat`, `fix`, `docs`, `test`, `refactor`, `chore`, `ci`. Mark breaking changes with
`!` or a `BREAKING CHANGE:` footer.

## Pull requests

- Keep them small: under about 400 changed lines.
- Fill in the pull-request template, including the definition-of-done checklist.
- Propose any new package in the description with the reason, and say if it fetches anything
  over the network at build time (see [Database](#database) for the one that does).
- Update golden files only in a dedicated commit, with before and after screenshots.
- PRs are **squash-merged**, so the PR title becomes the commit on `main`: write it as a
  Conventional Commit.
- Requirement changes are made by editing `docs/PRD.md` in a pull request.

## Tests

- Read the time only through the injected `Clock` (`lib/data/services/clock.dart`). A test in
  `test/architecture/` fails if `DateTime.now` appears anywhere in `lib/` other than the real
  implementation, `lib/data/services/system_clock.dart`. Another fails if anything under
  `lib/domain/` imports Flutter. Tests control time with `FakeClock`; shared helpers live in
  `test/helpers/` (import `helpers.dart`).
- Golden tests run only on Linux, matching CI; on macOS and Windows they are skipped. To generate
  or update goldens, run the **Update goldens** workflow on your branch, from the Actions tab or
  with `gh workflow run update-goldens.yml --ref <branch>`. It runs `flutter test --update-goldens`
  on the CI runner with the pinned Flutter and uploads the images as the `goldens` artifact.
  Download it with `gh run download <run-id> -n goldens -D test` and commit the images in a
  dedicated commit, with before and after screenshots in the PR.
- The golden matrix (`test/ui/cube/widgets/face_widget_golden_test.dart`) covers every face in
  the app's one dark theme: the Clock face, and each duration face idle, arming, running and in
  its last 60 s, saved as `goldens/face_<minutes>_<state>.png`. Golden tests call
  `loadAppFonts()` (from `test/helpers/`) so text renders in the bundled Space Grotesk and Inter;
  other tests use the test font.

### Kotlin unit tests

The Android side of Focus lock (`android/app/src/main/kotlin/.../focuslock/`) has JUnit tests that
run on the JVM, with no device. One checks its channel names against the Dart contract,
`lib/data/services/focus_lock_channel.dart`. The first command creates the gitignored `gradlew`:

```sh
flutter build apk --debug --config-only
cd android && ./gradlew :app:testDebugUnitTest
```

### Database

All app data lives in one local drift (SQLite) database behind `DatabaseService`
(`lib/data/database/`), which only repositories call. A test in `test/architecture/` fails if
anything else under `lib/` imports drift or SQLite. Repository tests run over
`DatabaseService.inMemory()`; `pumpApp` and view-model tests use `deviceDatabase(prefs)` from
`test/helpers/`, an in-memory database that survives a simulated restart and migrates any Phase 1
values in `prefs` on first open.

**Builds download SQLite once.** The app makes no network calls, but the build does: the build
hook of `package:sqlite3` (3.x, under drift and drift_flutter) downloads a precompiled SQLite
library for each target from the package's GitHub releases, checks it against sha256 hashes
pinned in the package, and caches it in `.dart_tool/hooks_runner/shared/sqlite3/`. So the first
`flutter test`, `flutter run` or `flutter build` after a clean checkout (or a `sqlite3` upgrade)
needs network access; later builds reuse the cache. The hook's user-defines (`hooks:
user_defines: sqlite3:` in `pubspec.yaml`, see the package's `doc/hook.md`) can avoid it, but
none is a clean fit, so we use the default:

- `source: system` loads the OS's SQLite, which Android does not offer to apps.
- `source: source` compiles a vendored `sqlite3.c` amalgamation (about 9 MB) that we would have
  to commit and keep up to date, with every platform's C toolchain.
- `url_pattern` points the download at an internal mirror, which we don't have.

The generated code is committed, so tests need no code generation. After changing a table:

1. Bump `schemaVersion` in `lib/data/database/app_database.dart` and add the upgrade step to
   `lib/data/database/migrations.dart`.
2. Regenerate: `dart run build_runner build`, then `dart run drift_dev make-migrations`, which
   snapshots the new schema in `drift_schemas/` and writes its test helpers to `test/drift/`.
3. Make sure `test/drift/app/migration_test.dart` upgrades every earlier version.
4. Let Import read backups of the old version: add its loader to `_olderBackups` in
   `migrations.dart` (create the old tables from the generated per-version schema, insert the
   rows, set `user_version`), so the backup is upgraded by the same steps. Add a test in
   `test/data/repositories/backup_repository_test.dart` that imports a backup of every earlier
   version.

### Integration tests

`integration_test/` holds end-to-end tests that run the whole app on a device or simulator:
the core loop (flip to 25, count down, finish, auto-roll to the 5-minute break), a running
session keeping time within 1 s across background and resume, and a whole day from a fresh
install (plan, focus, check in, take the break, read the recap). They are not part of
`flutter test`. Run them with a device or simulator attached:

```sh
flutter test integration_test -d <device-id>
```

CI runs them on an Android emulator with its networking off (the `integration-offline` job), so
every change proves the day works offline. `tool/ci/take_device_offline.sh` turns on airplane
mode and turns Wi-Fi and mobile data off, and fails unless the device can no longer reach the
internet. To try it locally, start an emulator (API 30+) and run the script before the tests.

`test/data/database/storage_budget_test.dart` checks the storage budget in `flutter test`: a
generated year of heavy daily use stays under 5 MB, and opening the database plus reading
today's recap takes under 50 ms.

### iOS native tests

Focus lock on iOS lives in `ios/Runner/FocusLock/`, two app extensions (`ios/FocusLockShield/`,
`ios/FocusLockMonitor/`) and what they share (`ios/FocusLockShared/`). `ios/RunnerTests/` holds
its tests, among them the Swift side of the channel contract. CI has no macOS job, so run them
on a Mac after changing either side of the channel:

```sh
flutter build ios --simulator --debug
cd ios && xcodebuild test -workspace Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:RunnerTests
```

## Releases

Bump `version:` in `pubspec.yaml` (semantic versioning, `1.0.0+1`), add a `CHANGELOG.md` entry,
run the integration tests (`flutter test integration_test`) on an iOS and an Android device or
simulator, run [docs/qa-checklist.md](docs/qa-checklist.md) on real devices, and tag `vX.Y.Z`.
