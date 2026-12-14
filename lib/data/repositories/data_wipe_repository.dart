import 'dart:async';

import 'package:cubodoro/data/database/database_service.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The single source of truth for deleting all the app's data, as on a
/// fresh install: the database and the preferences.
class DataWipeRepository {
  /// Creates the repository over the app's [_database] and [_prefs].
  new({required this._database, required this._prefs});

  final DatabaseService _database;
  final SharedPreferencesAsync _prefs;
  final _deleted = StreamController<void>.broadcast();

  /// Deletes all the app's data, as on a fresh install: empties the
  /// database, then clears the preferences. Never throws.
  ///
  /// The database goes first, in one transaction, so if it fails nothing
  /// changes and the result is [DeleteAllFailed]. It comes back marked as
  /// migrated, so if the preferences then fail to clear, the Phase 1
  /// values left in them never migrate into it; the result is still
  /// [DeleteAllFailed], but [deleted] fires, as the data did change.
  Future<DeleteAllResult> deleteAll() async {
    try {
      await _database.deleteAll();
    } on Object catch (error) {
      debugPrint('DataWipeRepository: deleting the database failed ($error)');
      return DeleteAllFailed(error);
    }
    final result = await _clearPrefs();
    // Only now, so whatever starts again reads the cleared preferences.
    _deleted.add(null);
    return result;
  }

  Future<DeleteAllResult> _clearPrefs() async {
    try {
      await _prefs.clear();
      return const AllDataDeleted();
    } on Object catch (error) {
      debugPrint('DataWipeRepository: clearing preferences failed ($error)');
      return DeleteAllFailed(error);
    }
  }

  /// Fires after each [deleteAll] that emptied the database, so the app
  /// can start again as on a fresh install.
  Stream<void> get deleted => _deleted.stream;

  /// Stops [deleted].
  Future<void> dispose() => _deleted.close();
}

/// What a [DataWipeRepository.deleteAll] came to.
sealed class DeleteAllResult {
  const new();
}

/// All the app's data is gone, as on a fresh install.
final class AllDataDeleted extends DeleteAllResult {
  /// The one way a delete succeeds.
  const new();
}

/// The data could not be deleted: storage failed with [error].
final class DeleteAllFailed extends DeleteAllResult {
  /// Creates the result for a storage failure.
  const new(this.error);

  /// What storage raised.
  final Object error;
}
