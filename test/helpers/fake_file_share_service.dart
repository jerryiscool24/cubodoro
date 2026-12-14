import 'dart:ui';

import 'package:cubodoro/data/services/file_share_service.dart';

/// A [FileShareService] for tests: keeps the files it is handed instead of
/// opening the share sheet, and hands back [picked] instead of opening the
/// file picker.
final class FakeFileShareService implements FileShareService {
  /// Every file handed to the share sheet, oldest first.
  final List<FileData> shared = [];

  /// Every text handed to the share sheet, oldest first.
  final List<String> sharedTexts = [];

  /// The error the next shares throw, as when the share sheet fails to
  /// open; none by default.
  Exception? shareError;

  /// The file the user picks; none (they cancel) by default.
  FileData? picked;

  /// The error the next picks throw, as when the file picker fails to open
  /// or the file cannot be read; none by default.
  Exception? pickError;

  @override
  Future<void> shareFile(FileData file, {Rect? origin}) async {
    if (shareError case final error?) throw error;
    shared.add(file);
  }

  @override
  Future<void> shareText(String text, {Rect? origin}) async {
    if (shareError case final error?) throw error;
    sharedTexts.add(text);
  }

  @override
  Future<FileData?> pickFile() async {
    if (pickError case final error?) throw error;
    return picked;
  }
}
