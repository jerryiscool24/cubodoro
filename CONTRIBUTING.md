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
- Propose any new package in the description with the reason.
- Update golden files only in a dedicated commit, with before and after screenshots.
- PRs are **squash-merged**, so the PR title becomes the commit on `main`: write it as a
  Conventional Commit.
- Requirement changes are made by editing `docs/PRD.md` in a pull request.

## Releases

Bump `version:` in `pubspec.yaml` (semantic versioning, `1.0.0+1`), add a `CHANGELOG.md` entry,
run [docs/qa-checklist.md](docs/qa-checklist.md) on real devices, and tag `vX.Y.Z`.
