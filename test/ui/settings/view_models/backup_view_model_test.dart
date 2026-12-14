import 'dart:convert';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/backup_repository.dart';
import 'package:cubodoro/data/repositories/data_wipe_repository.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/ui/settings/view_models/backup_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

/// How an import ends (#47) when the file is a backup but cannot be
/// restored: never as "not a Cubodoro backup".
void main() {
  /// An empty backup file at [schemaVersion].
  FileData backupAt(int schemaVersion) => FileData(
    name: 'backup.json',
    bytes: utf8.encode(
      jsonEncode({
        'app': 'cubodoro',
        'schemaVersion': schemaVersion,
        for (final table in DatabaseService.tableNames) table: <Object?>[],
      }),
    ),
  );

  BackupViewModel viewModelOver(DatabaseService database, FileData picked) =>
      BackupViewModel(
        backupRepository: BackupRepository(
          database: database,
          clock: FakeClock(testNow),
        ),
        dataWipeRepository: DataWipeRepository(
          database: database,
          prefs: emptyPrefs(),
        ),
        fileShare: FakeFileShareService()..picked = picked,
      );

  test('a database that fails while importing is not a bad file', () async {
    final database = DatabaseService.inMemory();
    final viewModel = viewModelOver(database, backupAt(1));

    final outcome = await viewModel.import(
      confirm: () async {
        await database.close();
        return true;
      },
    );

    expect(outcome, ImportOutcome.importFailed);
  });

  test('a backup too old for this build is not a bad file', () async {
    // A later build, at schema 3, that can no longer read schema 1.
    final later = MockDatabaseService();
    when(() => later.schemaVersion).thenReturn(3);
    when(() => later.canRestore(any())).thenReturn(false);
    final viewModel = viewModelOver(later, backupAt(1));
    var asked = false;

    final outcome = await viewModel.import(confirm: () async => asked = true);

    expect(outcome, ImportOutcome.olderVersion);
    expect(asked, isFalse, reason: 'there is nothing to ask about');
  });
}
