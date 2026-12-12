import 'package:cubodoro/data/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

/// Runs [seed] over the drift tables of the SQLite [storage] that a
/// `DatabaseService` has already opened, for the rows no repository writes
/// yet: plans and tasks only.
///
/// Seed faces, settings and session records through `FacesRepository`,
/// `SettingsRepository` and `SessionRepository`, so a test never writes a
/// row the app could not. For arranging a test only: assert through the
/// app's own interfaces.
Future<void> seedTables(
  Database storage,
  Future<void> Function(AppDatabase db) seed,
) async {
  final db = AppDatabase(
    NativeDatabase.opened(storage, closeUnderlyingOnClose: false),
  );
  try {
    await seed(db);
  } finally {
    await db.close();
  }
}
