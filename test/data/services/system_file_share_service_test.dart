import 'dart:convert';
import 'dart:ui';

import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/data/services/system_file_share_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

/// A share platform that keeps what it is asked to share.
final class _RecordingSharePlatform extends SharePlatform {
  final List<ShareParams> shared = [];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return const ShareResult('', ShareResultStatus.dismissed);
  }
}

void main() {
  group('SystemFileShareService', () {
    test('hands the file, its name and type to the share sheet', () async {
      final platform = _RecordingSharePlatform();
      final service = SystemFileShareService(share: SharePlus.custom(platform));

      await service.shareFile(
        FileData(
          name: 'cubodoro-backup-2026-12-12.json',
          bytes: utf8.encode('{"schemaVersion":1}'),
        ),
        origin: const Rect.fromLTWH(10, 20, 30, 40),
      );

      final params = platform.shared.single;
      final file = params.files!.single;
      expect(params.fileNameOverrides, ['cubodoro-backup-2026-12-12.json']);
      expect(file.mimeType, 'application/json');
      expect(utf8.decode(await file.readAsBytes()), '{"schemaVersion":1}');
      expect(params.sharePositionOrigin, const Rect.fromLTWH(10, 20, 30, 40));
    });
  });
}
