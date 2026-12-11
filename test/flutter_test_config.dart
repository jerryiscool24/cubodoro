import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Shared config that `flutter test` runs around every test file.
///
/// Golden images are pinned to Linux, the OS CI runs on: text and
/// anti-aliasing render slightly differently on macOS and Windows, so
/// goldens are only compared (and only written) on Linux. Elsewhere every
/// golden comparison is skipped with a notice.
///
/// To create or update goldens from macOS, run the tests in an x86-64 Linux
/// container (matching the ubuntu CI runner) with the pinned Flutter
/// version, from the repo root:
///
/// ```sh
/// docker run --rm --platform linux/amd64 -v "$PWD":/app -w /app \
///   ghcr.io/cirruslabs/flutter:3.50.2 \
///   sh -c 'flutter pub get && flutter test --update-goldens'
/// ```
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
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
      'Goldens must be generated on Linux; see test/flutter_test_config.dart.',
    );
  }

  @override
  Uri getTestUri(Uri key, int? version) => key;
}
