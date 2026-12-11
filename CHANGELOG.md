# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Versions match `version:` in
`pubspec.yaml` (`MAJOR.MINOR.PATCH+BUILD`).

## [Unreleased]

## [1.0.0+1] - Unreleased

### Added

- Project foundation (M0): Flutter project for iOS 15+ and Android 7.0+, MVVM folder layout, lints,
  CI, injectable Clock, PRD, QA checklist, pull-request template and contributing notes.

### Changed

- Minimum iOS version is 15 instead of the PRD's original 13, because Flutter 3.50.2 cannot
  target iOS 13 or 14.

### Known issues

- The Linux golden `test/ui/cube/widgets/goldens/cube_view.png` is not committed yet. It must be
  generated on Linux (see "Tests" in `CONTRIBUTING.md`) before CI's golden test can pass.
