import 'dart:ui';

import 'package:cubodoro/data/services/file_share_service.dart';

/// A [FileShareService] for tests: keeps the files it is handed instead of
/// opening the share sheet.
final class FakeFileShareService implements FileShareService {
  /// Every file handed to the share sheet, oldest first.
  final List<FileData> shared = [];

  /// The error the next shares throw, as when the share sheet fails to
  /// open; none by default.
  Exception? shareError;

  @override
  Future<void> shareFile(FileData file, {Rect? origin}) async {
    if (shareError case final error?) throw error;
    shared.add(file);
  }
}
