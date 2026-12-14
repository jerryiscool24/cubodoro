import 'dart:ui';

import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:share_plus/share_plus.dart' hide XFile;

/// The real [FileShareService], backed by the system share sheet through
/// share_plus and the system file picker through file_selector.
///
/// Neither makes network calls. share_plus writes the file to the app's
/// temporary directory (through path_provider) and hands its path to the
/// platform's share sheet. file_selector opens the platform's document
/// picker (`ACTION_OPEN_DOCUMENT` on Android, `UIDocumentPickerViewController`
/// on iOS) and reads the picked file through the system.
final class SystemFileShareService implements FileShareService {
  /// Creates the service over [share], the device's share sheet by default,
  /// and [fileSelector], the device's file picker by default.
  new({SharePlus? share, FileSelectorPlatform? fileSelector})
    : _share = share ?? SharePlus.instance,
      _fileSelector = fileSelector ?? FileSelectorPlatform.instance;

  final SharePlus _share;
  final FileSelectorPlatform _fileSelector;

  /// The files the picker offers: JSON, and plain text or untyped files,
  /// since some file stores lose a backup's type.
  static const _backupTypes = XTypeGroup(
    label: 'JSON',
    extensions: ['json'],
    mimeTypes: ['application/json', 'text/plain', 'application/octet-stream'],
    uniformTypeIdentifiers: ['public.json', 'public.plain-text'],
  );

  @override
  Future<void> shareFile(FileData file, {Rect? origin}) => _share.share(
    ShareParams(
      files: [
        XFile.fromData(file.bytes, name: file.name, mimeType: _mimeOf(file)),
      ],
      fileNameOverrides: [file.name],
      sharePositionOrigin: origin,
    ),
  );

  @override
  Future<ServiceResult<void>> shareText(String text, {Rect? origin}) =>
      guardService(
        'SystemFileShareService',
        () =>
            _share.share(ShareParams(text: text, sharePositionOrigin: origin)),
      );

  @override
  Future<FileData?> pickFile() async {
    final picked = await _fileSelector.openFile(
      acceptedTypeGroups: const [_backupTypes],
    );
    if (picked == null) return null;
    return FileData(name: picked.name, bytes: await picked.readAsBytes());
  }
}

String _mimeOf(FileData file) => file.name.endsWith('.json')
    ? 'application/json'
    : 'application/octet-stream';
