import 'dart:convert';
import 'dart:ui';

import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/data/services/service_result.dart';
import 'package:cubodoro/data/services/system_file_share_service.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart' hide XFile;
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

/// A share platform whose sheet never opens.
final class _FailingSharePlatform extends SharePlatform {
  @override
  Future<ShareResult> share(ShareParams params) =>
      Future.error(Exception('No share sheet'));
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

    test('hands text to the share sheet', () async {
      final platform = _RecordingSharePlatform();
      final service = SystemFileShareService(share: SharePlus.custom(platform));

      final result = await service.shareText(
        'Lost time is never found again.',
        origin: const Rect.fromLTWH(1, 2, 3, 4),
      );

      expect(result, isA<ServiceSuccess<void>>());

      final params = platform.shared.single;
      expect(params.text, 'Lost time is never found again.');
      expect(params.files, anyOf(isNull, isEmpty));
      expect(params.sharePositionOrigin, const Rect.fromLTWH(1, 2, 3, 4));
    });

    test('a share sheet that fails to open is a failure', () async {
      final service = SystemFileShareService(
        share: SharePlus.custom(_FailingSharePlatform()),
      );

      final result = await service.shareText('Lost time is never found.');

      expect(result, isA<ServiceFailure<void>>());
    });

    test('reads the file the user picks, offering JSON files', () async {
      final picker = _FakeFileSelector()
        ..picked = XFile.fromData(
          utf8.encode('{"app":"cubodoro"}'),
          path: '/picked/cubodoro-backup-2026-12-01.json',
        );
      final service = SystemFileShareService(fileSelector: picker);

      final file = await service.pickFile();

      expect(file?.name, 'cubodoro-backup-2026-12-01.json');
      expect(utf8.decode(file!.bytes), '{"app":"cubodoro"}');
      final types = picker.offered!.single;
      expect(types.mimeTypes, contains('application/json'));
      expect(types.uniformTypeIdentifiers, contains('public.json'));
    });

    test('picks nothing when the user cancels', () async {
      final service = SystemFileShareService(fileSelector: _FakeFileSelector());

      expect(await service.pickFile(), isNull);
    });
  });
}

/// A file picker that hands back [picked] and keeps the types it offered.
final class _FakeFileSelector extends FileSelectorPlatform {
  XFile? picked;
  List<XTypeGroup>? offered;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    offered = acceptedTypeGroups;
    return picked;
  }
}
