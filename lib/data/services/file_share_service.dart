import 'dart:typed_data';
import 'dart:ui';

import 'package:cubodoro/data/services/service_result.dart';

/// A file held in memory: its name and its bytes.
final class FileData {
  /// Creates the file [name] holding [bytes].
  const new({required this.name, required this.bytes});

  /// The file name, with its extension, for example
  /// `cubodoro-backup-2026-12-12.json`.
  final String name;

  /// The file's contents.
  final Uint8List bytes;
}

/// Moves files between the app and the rest of the device, through the
/// system's own sheets.
///
/// Everything that hands a file to the user takes a [FileShareService] by
/// constructor, so tests can swap in a fake and check what was shared. The
/// real implementation is `SystemFileShareService`, which makes no network
/// calls.
abstract interface class FileShareService {
  /// Offers [file] to the system share sheet, so the user can save or send
  /// it (Files, Drive, email). Completes once the sheet is dismissed.
  ///
  /// [origin] is the area, in global coordinates, of the control that asked
  /// for the share; on iPad the sheet points at it.
  Future<void> shareFile(FileData file, {Rect? origin});

  /// Offers [text] to the system share sheet, so the user can send or copy
  /// it. Completes once the sheet is dismissed, with a [ServiceFailure] if
  /// it failed to open. [origin] is as for [shareFile].
  Future<ServiceResult<void>> shareText(String text, {Rect? origin});

  /// Opens the system file picker and reads the file the user picks.
  /// Completes with null if they pick none.
  Future<FileData?> pickFile();
}
