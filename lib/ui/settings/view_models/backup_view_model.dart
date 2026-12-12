import 'dart:ui';

import 'package:cubodoro/data/repositories/backup_repository.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:flutter/foundation.dart';

/// The settings sheet's Data section: exports all the app's data through
/// the share sheet.
class BackupViewModel {
  /// Creates the view model over the [_backupRepository] and the
  /// [_fileShare] service.
  const new({required this._backupRepository, required this._fileShare});

  final BackupRepository _backupRepository;
  final FileShareService _fileShare;

  /// Writes every table to a dated backup file and offers it to the share
  /// sheet, pointing at [origin] on iPad.
  ///
  /// Completes with whether the file reached the share sheet; a failure is
  /// logged, not thrown.
  Future<bool> export({Rect? origin}) async {
    try {
      final file = await _backupRepository.exportFile();
      await _fileShare.shareFile(file, origin: origin);
      return true;
    } on Object catch (error) {
      debugPrint('BackupViewModel: export failed ($error)');
      return false;
    }
  }
}
