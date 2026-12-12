import 'dart:convert';

import 'package:cubodoro/data/database/app_database.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the Phase 1 preferences are copied before they are migrated.
abstract final class Phase1Backup {
  /// The preferences key holding the raw Phase 1 values as one JSON object
  /// (`faces`, `autoCycle`, `dailyGoal`, `dailyStats`, each only if it was
  /// set).
  ///
  /// Written before the migration and never removed, so a failed migration
  /// can be retried and the values recovered.
  static const key = 'phase1Backup';
}

/// The preference keys Phase 1 stored its values under.
abstract final class Phase1Keys {
  /// The edited faces, as a JSON list.
  static const faces = 'faces';

  /// Whether auto cycle is on, as a bool.
  static const autoCycle = 'autoCycle';

  /// The daily goal, as an int.
  static const dailyGoal = 'dailyGoal';

  /// The focus rounds counted on one local date, as a JSON object
  /// `{"date": "yyyy-mm-dd", "rounds": n}`.
  static const dailyStats = 'dailyStats';
}

const String _facesKey = Phase1Keys.faces;
const String _autoCycleKey = Phase1Keys.autoCycle;
const String _dailyGoalKey = Phase1Keys.dailyGoal;
const String _dailyStatsKey = Phase1Keys.dailyStats;

/// The setting that marks the Phase 1 migration done, so it runs once.
const phase1MigratedKey = 'phase1Migrated';

/// Moves a Phase 1 user's faces, auto cycle, daily goal and day's count of
/// rounds from [prefs] into [db], once and silently.
///
/// The count becomes that many completed session records of 0 planned
/// seconds on the first focus face, at the start of the local date Phase 1
/// counted them on: they count as that day's rounds but add no focus time.
///
/// The raw values are backed up under [Phase1Backup.key] first, then written
/// in one transaction that also marks the migration done. Rows already in
/// [db] are kept. On any failure nothing is written, the app runs on the
/// defaults, and the migration runs again on the next launch. It never
/// throws.
Future<void> migratePhase1(AppDatabase db, SharedPreferencesAsync prefs) async {
  try {
    final done =
        await (db.select(db.settings)
              ..where((setting) => setting.key.equals(phase1MigratedKey)))
            .getSingleOrNull();
    if (done != null) return;

    final faces = await prefs.getString(_facesKey);
    final autoCycle = await prefs.getBool(_autoCycleKey);
    final dailyGoal = await prefs.getInt(_dailyGoalKey);
    final dailyStats = await prefs.getString(_dailyStatsKey);
    final raw = {
      _facesKey: ?faces,
      _autoCycleKey: ?autoCycle,
      _dailyGoalKey: ?dailyGoal,
      _dailyStatsKey: ?dailyStats,
    };
    if (raw.isNotEmpty) {
      await prefs.setString(Phase1Backup.key, jsonEncode(raw));
    }

    final decodedFaces = _decodeFaces(faces);
    await db.transaction(() async {
      for (final face in decodedFaces) {
        await db.into(db.faces).insert(face, mode: InsertMode.insertOrIgnore);
      }
      for (final round in _decodeRounds(dailyStats, decodedFaces)) {
        await db.into(db.sessions).insert(round);
      }
      // Encoded as SettingsRepository stores them, under its keys.
      Future<void> putSetting(String key, String value) => db
          .into(db.settings)
          .insert(
            SettingsCompanion.insert(key: key, value: value),
            mode: InsertMode.insertOrIgnore,
          );
      if (autoCycle != null) await putSetting('autoCycle', '$autoCycle');
      if (dailyGoal != null) await putSetting('dailyGoal', '$dailyGoal');
      await putSetting(phase1MigratedKey, 'true');
    });
  } on Object catch (error) {
    debugPrint('Phase 1 migration failed, retrying next launch ($error)');
  }
}

/// The faces Phase 1 stored as a JSON list; none if [json] is missing or
/// corrupt, as Phase 1 itself then showed the defaults.
List<FacesCompanion> _decodeFaces(String? json) {
  if (json == null) return const [];
  try {
    return switch (jsonDecode(json)) {
      final List<Object?> entries => [
        for (final entry in entries) ?_decodeFace(entry),
      ],
      _ => const [],
    };
  } on FormatException {
    return const [];
  }
}

/// Phase 1's slot names, in `FaceSlot` order: the index is the position.
const _slots = ['clock', 'first', 'second', 'third', 'fourth', 'fifth'];

/// Phase 1's `FaceKind` names and the kind each is stored as.
const _kinds = {'focus': 'focus', 'breakTime': 'break'};

FacesCompanion? _decodeFace(Object? json) {
  if (json
      case {
        'slot': final String slot,
        'minutes': final int minutes,
        'label': final String label,
        'ringColor': final int ringColor,
        'kind': final String kind,
      }
      when _slots.indexOf(slot) > 0 && _kinds.containsKey(kind)) {
    return FacesCompanion.insert(
      position: _slots.indexOf(slot),
      kind: _kinds[kind]!,
      minutes: minutes,
      label: label,
      ringColor: ringColor,
    );
  }
  return null;
}

/// The rounds Phase 1 counted in [json], as completed records on the first
/// focus face among [edited] and the defaults; none if [json] is missing or
/// corrupt, as Phase 1 then read 0.
List<SessionsCompanion> _decodeRounds(
  String? json,
  List<FacesCompanion> edited,
) {
  if (json == null) return const [];
  final DateTime day;
  final int rounds;
  try {
    switch (jsonDecode(json)) {
      case {'date': final String date, 'rounds': final int count}:
        day = DateTime.parse(date);
        rounds = count;
      default:
        return const [];
    }
  } on FormatException {
    return const [];
  }

  // Phase 1 counted rounds only on focus faces. With none left, they go on
  // the default focus face and no longer count, as no session could.
  final editedKinds = {
    for (final face in edited) face.position.value: face.kind.value,
  };
  final focusFace = Face.defaults.firstWhere(
    (face) =>
        (editedKinds[face.slot.index] ?? _kindNames[face.kind]) == 'focus',
    orElse: () => Face.defaults[2],
  );
  final at = DateTime(day.year, day.month, day.day).toUtc();
  return [
    for (var i = 0; i < rounds; i++)
      SessionsCompanion.insert(
        faceId: focusFace.slot.index,
        startedAt: at,
        endedAt: at,
        plannedSeconds: 0,
        outcome: SessionOutcome.completed,
      ),
  ];
}

/// How the database stores each face kind.
const Map<FaceKind, String> _kindNames = {
  FaceKind.focus: 'focus',
  FaceKind.breakTime: 'break',
};
