import 'dart:ui';

import 'package:cubodoro/data/repositories/backup_repository.dart';
import 'package:cubodoro/data/repositories/data_wipe_repository.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:flutter/foundation.dart';

/// How an [BackupViewModel.import] ended.
enum ImportOutcome {
  /// The backup replaced all the app's data.
  imported,

  /// The user picked no file, or chose to keep their data.
  cancelled,

  /// The backup is from a newer version of the app; nothing changed.
  newerVersion,

  /// The backup is from a version of the app too old for this one to read;
  /// nothing changed.
  olderVersion,

  /// The file is not a Cubodoro backup, or is damaged; nothing changed.
  notABackup,

  /// The file picker failed, or the file could not be read; nothing
  /// changed.
  failed,

  /// The backup could not be written to the app's storage; nothing changed.
  importFailed,
}

/// How a [BackupViewModel.deleteAll] ended.
enum DeleteOutcome {
  /// All the app's data is gone, as on a fresh install.
  deleted,

  /// The user chose to keep their data; nothing changed.
  cancelled,

  /// The data could not be deleted.
  failed,
}

/// The settings sheet's Data section: exports all the app's data through
/// the share sheet, imports it from a file the user picks, and deletes it.
class BackupViewModel {
  /// Creates the view model over the [_backupRepository], the
  /// [_dataWipeRepository] and the [_fileShare] service.
  const new({
    required this._backupRepository,
    required this._dataWipeRepository,
    required this._fileShare,
  });

  final BackupRepository _backupRepository;
  final DataWipeRepository _dataWipeRepository;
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

  /// Lets the user pick a backup file and, if it is one this build can
  /// read and [confirm] completes with true, replaces all the app's data
  /// with it.
  ///
  /// [confirm] is asked only once the file has been checked, so a file that
  /// is no backup is refused without asking. Never throws.
  Future<ImportOutcome> import({
    required Future<bool> Function() confirm,
  }) async {
    final FileData? file;
    try {
      file = await _fileShare.pickFile();
    } on Object catch (error) {
      debugPrint('BackupViewModel: picking a file failed ($error)');
      return ImportOutcome.failed;
    }
    if (file == null) return ImportOutcome.cancelled;
    switch (_backupRepository.check(file)) {
      case NotABackup():
        return ImportOutcome.notABackup;
      case NewerBackup():
        return ImportOutcome.newerVersion;
      case OlderBackup():
        return ImportOutcome.olderVersion;
      case final Backup backup:
        if (!await confirm()) return ImportOutcome.cancelled;
        return switch (await _backupRepository.restore(backup)) {
          RestoreResult.restored => ImportOutcome.imported,
          RestoreResult.damaged => ImportOutcome.notABackup,
          RestoreResult.failed => ImportOutcome.importFailed,
        };
    }
  }

  /// Deletes all the app's data, as on a fresh install, once [confirm]
  /// completes with true. Never throws.
  Future<DeleteOutcome> deleteAll({
    required Future<bool> Function() confirm,
  }) async {
    if (!await confirm()) return DeleteOutcome.cancelled;
    return switch (await _dataWipeRepository.deleteAll()) {
      AllDataDeleted() => DeleteOutcome.deleted,
      DeleteAllFailed() => DeleteOutcome.failed,
    };
  }
}
