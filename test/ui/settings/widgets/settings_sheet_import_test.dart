import 'dart:convert';

import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/helpers.dart';

/// The settings sheet's Import (#47): the user picks a backup file and,
/// once they agree to replace their data, the app restores it and the cube
/// shows it at once.
void main() {
  /// A backup holding a break face called Walk in the second slot, a goal
  /// of 3 rounds, auto cycle off and two focus rounds completed today
  /// ([testNow]) on the third (focus) face.
  FileData walkBackup({int schemaVersion = 1}) {
    Map<String, Object?> round(int id, String start, String end) => {
      'id': id,
      'faceId': 3,
      'kind': 'focus',
      'taskId': null,
      'startedAt': start,
      'endedAt': end,
      'plannedSeconds': 1500,
      'outcome': 'completed',
    };
    final today = testNow.toUtc();
    final json = {
      'app': 'cubodoro',
      'schemaVersion': schemaVersion,
      'faces': [
        {
          'id': 1,
          'position': 2,
          'kind': 'break',
          'minutes': 10,
          'label': 'Walk',
          'ringColor': 0xFF2BB5A8,
        },
      ],
      'plans': <Object?>[],
      'tasks': <Object?>[],
      'sessions': [
        round(
          1,
          today.subtract(const Duration(minutes: 60)).toIso8601String(),
          today.subtract(const Duration(minutes: 35)).toIso8601String(),
        ),
        round(
          2,
          today.subtract(const Duration(minutes: 30)).toIso8601String(),
          today.subtract(const Duration(minutes: 5)).toIso8601String(),
        ),
      ],
      'settings': [
        {'key': 'autoCycle', 'value': 'false'},
        {'key': 'dailyGoal', 'value': '3'},
      ],
    };
    return FileData(
      name: 'cubodoro-backup-2026-12-01.json',
      bytes: utf8.encode(jsonEncode(json)),
    );
  }

  /// Boots the app with [fileShare] and opens the settings sheet from the
  /// Clock face.
  Future<void> openSettings(
    WidgetTester tester,
    FakeFileShareService fileShare, {
    MockSharedPreferencesAsync? prefs,
  }) async {
    await tester.pumpApp(
      clock: FakeClock(testNow),
      prefs: prefs ?? memoryPrefs(),
      fileShare: fileShare,
    );
    await tester.longPress(find.byType(CubeView));
    await tester.pumpAndSettle();
  }

  /// Lets work on SQLite, which runs outside fake time, finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> tapImport(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Import'));
    await tester.tap(find.text('Import'));
    await settle(tester);
  }

  CubeViewModel cube(WidgetTester tester) =>
      tester.element(find.byType(CubeView)).read<CubeViewModel>();

  testWidgets('asks before replacing the data', (tester) async {
    final fileShare = FakeFileShareService()..picked = walkBackup();
    await openSettings(tester, fileShare);

    await tapImport(tester);

    expect(find.text('Replace your data?'), findsOneWidget);
    expect(find.text('Replace'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('cancelling the question changes nothing', (tester) async {
    final fileShare = FakeFileShareService()..picked = walkBackup();
    await openSettings(tester, fileShare);

    await tapImport(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);

    expect(find.text('Replace your data?'), findsNothing);
    expect(find.text('8 rounds'), findsOneWidget);
    expect(cube(tester).faceIn(FaceSlot.second)?.label, isNot('Walk'));
    expect(cube(tester).today.roundsToday, 0);
  });

  testWidgets('does nothing when no file is picked', (tester) async {
    await openSettings(tester, FakeFileShareService());

    await tapImport(tester);

    expect(find.text('Replace your data?'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('replaces the data, and the cube shows it without a restart', (
    tester,
  ) async {
    final fileShare = FakeFileShareService()..picked = walkBackup();
    await openSettings(tester, fileShare);

    await tapImport(tester);
    await tester.tap(find.text('Replace'));
    await settle(tester);

    expect(find.text('Backup imported'), findsOneWidget);
    expect(find.text('3 rounds'), findsOneWidget);
    final viewModel = cube(tester);
    expect(viewModel.faceIn(FaceSlot.second)?.label, 'Walk');
    expect(viewModel.faceIn(FaceSlot.second)?.kind, FaceKind.breakTime);
    expect(viewModel.autoCycle, isFalse);
    expect((viewModel.today.roundsToday, viewModel.today.goal), (2, 3));
  });

  testWidgets('refuses a backup from a newer version, saying why', (
    tester,
  ) async {
    final fileShare = FakeFileShareService()
      ..picked = walkBackup(schemaVersion: 99);
    await openSettings(tester, fileShare);

    await tapImport(tester);

    expect(find.text('Replace your data?'), findsNothing);
    expect(
      find.text(
        'This backup is from a newer version of Cubodoro. '
        'Update the app, then try again.',
      ),
      findsOneWidget,
    );
    expect(find.text('8 rounds'), findsOneWidget);
  });

  testWidgets('refuses a file that is not a backup', (tester) async {
    final fileShare = FakeFileShareService()
      ..picked = FileData(name: 'notes.txt', bytes: utf8.encode('hello'));
    await openSettings(tester, fileShare);

    await tapImport(tester);

    expect(find.text('Replace your data?'), findsNothing);
    expect(
      find.text(
        "This file isn't a Cubodoro backup, or it's damaged. "
        'Nothing was changed.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('refuses a damaged backup after asking, changing nothing', (
    tester,
  ) async {
    final damaged = jsonDecode(utf8.decode(walkBackup().bytes)) as Map;
    damaged['settings'] = [
      {'key': 'dailyGoal'},
    ];
    final fileShare = FakeFileShareService()
      ..picked = FileData(
        name: 'damaged.json',
        bytes: utf8.encode(jsonEncode(damaged)),
      );
    await openSettings(tester, fileShare);

    await tapImport(tester);
    await tester.tap(find.text('Replace'));
    await settle(tester);

    expect(
      find.text(
        "This file isn't a Cubodoro backup, or it's damaged. "
        'Nothing was changed.',
      ),
      findsOneWidget,
    );
    expect(find.text('8 rounds'), findsOneWidget);
    expect(cube(tester).faceIn(FaceSlot.second)?.label, isNot('Walk'));
  });

  testWidgets('says the import failed when storage fails, not the file', (
    tester,
  ) async {
    final prefs = memoryPrefs();
    final fileShare = FakeFileShareService()..picked = walkBackup();
    await openSettings(tester, fileShare, prefs: prefs);

    await tapImport(tester);
    await tester.runAsync(() => deviceDatabase(prefs).close());
    await tester.tap(find.text('Replace'));
    await settle(tester);

    expect(
      find.text("Couldn't import your data. Nothing was changed."),
      findsOneWidget,
    );
  });

  testWidgets('says so when the file cannot be opened', (tester) async {
    final fileShare = FakeFileShareService()
      ..pickError = Exception('no file picker');
    await openSettings(tester, fileShare);

    await tapImport(tester);

    expect(find.text("Couldn't open the file"), findsOneWidget);
  });
}
