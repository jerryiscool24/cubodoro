import 'package:cubodoro/data/database/database_service.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

/// The in-memory SQLite storage of each fake device, keyed by its
/// preferences.
final _storage = Expando<Database>('device database');

/// The open database of each fake device, keyed by its preferences.
final _open = Expando<_DeviceDatabase>('open device database');

/// The in-memory database of the device whose preferences are [prefs],
/// migrating Phase 1 values from [prefs] on its first open.
///
/// Calls for the same [prefs] share one open database, as the app does. Once
/// it is closed (the app is torn down), the next call opens the same data
/// again, as after an app restart.
DatabaseService deviceDatabase(SharedPreferencesAsync prefs) {
  if (_open[prefs] case final open? when !open.closed) return open;
  final storage = _storage[prefs] ??= sqlite3.openInMemory();
  return _open[prefs] = _DeviceDatabase(storage, prefs);
}

/// The SQLite storage behind [deviceDatabase] for [prefs], opening the
/// database (and creating its tables) first, so `seedTables` can fill it.
Future<Database> deviceStorage(SharedPreferencesAsync prefs) async {
  await deviceDatabase(prefs).faces();
  return _storage[prefs]!;
}

class _DeviceDatabase extends DatabaseService {
  new(Database storage, SharedPreferencesAsync prefs)
    : super(
        NativeDatabase.opened(storage, closeUnderlyingOnClose: false),
        phase1Prefs: prefs,
      );

  bool closed = false;

  @override
  Future<void> close() {
    closed = true;
    return super.close();
  }
}
