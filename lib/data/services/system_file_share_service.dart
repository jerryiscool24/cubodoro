import 'dart:ui';

import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:share_plus/share_plus.dart';

/// The real [FileShareService], backed by the system share sheet through
/// share_plus.
///
/// share_plus makes no network calls: it writes the file to the app's
/// temporary directory (through path_provider) and hands its path to the
/// platform's share sheet.
final class SystemFileShareService implements FileShareService {
  /// Creates the service over [share], the device's share sheet by default.
  new({SharePlus? share}) : _share = share ?? SharePlus.instance;

  final SharePlus _share;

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
}

String _mimeOf(FileData file) => file.name.endsWith('.json')
    ? 'application/json'
    : 'application/octet-stream';
