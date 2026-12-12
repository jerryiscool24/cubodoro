import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

/// Shared config that `flutter test` runs around every test file.
///
/// Drift's warning about several open databases is turned off: tests open
/// many in-memory ones.
///
/// Golden images are pinned to Linux, the OS CI runs on: text and
/// anti-aliasing render slightly differently on macOS and Windows, so
/// goldens are only compared (and only written) on Linux. Elsewhere every
/// golden comparison is skipped with a notice.
///
/// To create or update goldens from macOS or Windows, see "Tests" in
/// CONTRIBUTING.md.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Tests open many in-memory databases, one or more per test, each on its
  // own executor, so drift's warning about several instances is noise.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  if (!Platform.isLinux) {
    goldenFileComparator = const _SkipGoldensComparator();
  }
  await testMain();
}

/// Skips golden comparisons on any OS other than Linux.
final class _SkipGoldensComparator implements GoldenFileComparator {
  const new();

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    markTestSkipped(
      'Golden "$golden" skipped: goldens only run on Linux '
      '(see test/flutter_test_config.dart).',
    );
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) {
    throw UnsupportedError(
      'Goldens must be generated on Linux; see "Tests" in CONTRIBUTING.md.',
    );
  }

  @override
  Uri getTestUri(Uri key, int? version) => key;
}
