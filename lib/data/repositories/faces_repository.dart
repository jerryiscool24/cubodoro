import 'dart:convert';

import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_problem.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The single source of truth for the cube's five duration faces.
///
/// Faces are stored as JSON under one key. Until the user edits a face
/// nothing is stored and the defaults are returned. [saveFace] is the only
/// writer, and it stores only valid faces.
class FacesRepository {
  /// Creates the repository over the given key-value storage.
  const new({required this._prefs});

  /// The storage key holding the faces as a JSON list.
  static const storageKey = 'faces';

  final SharedPreferencesAsync _prefs;

  /// The five duration faces, one per slot, in slot order.
  ///
  /// Slots missing from storage keep their defaults. Unreadable or corrupt
  /// storage falls back to the defaults rather than failing the cube.
  Future<List<Face>> loadFaces() async {
    try {
      final stored = await _prefs.getString(storageKey);
      if (stored == null) return Face.defaults;
      final decoded = [
        for (final entry in jsonDecode(stored) as List<Object?>)
          ?_decode(entry),
      ];
      final bySlot = Face.bySlot(decoded);
      return [for (final face in Face.defaults) bySlot[face.slot] ?? face];
    } on Object catch (error) {
      // Corrupt JSON or a platform failure must never break the cube.
      debugPrint('FacesRepository: falling back to default faces ($error)');
      return Face.defaults;
    }
  }

  /// Stores [face] in place of the face in its slot, keeping the others.
  ///
  /// A face with [Face.problems] is rejected ([FaceRejected]) and nothing
  /// is stored. A storage failure is returned as [FaceSaveFailed], never
  /// thrown.
  Future<FaceSaveResult> saveFace(Face face) async {
    final problems = face.problems;
    if (problems.isNotEmpty) return FaceRejected(problems);
    try {
      // A face replaces the one in its slot, keeping its place.
      final faces = Face.bySlot([...await loadFaces(), face]).values;
      await _prefs.setString(
        storageKey,
        jsonEncode([for (final face in faces) _encode(face)]),
      );
      return FaceSaved(face);
    } on Object catch (error) {
      debugPrint('FacesRepository: could not save $face ($error)');
      return FaceSaveFailed(error);
    }
  }
}

/// What [FacesRepository.saveFace] came to.
sealed class FaceSaveResult {
  const new();
}

/// The face was stored.
final class FaceSaved extends FaceSaveResult {
  /// Creates the result for a stored [face].
  const new(this.face);

  /// The face as stored.
  final Face face;
}

/// The face was not stored because of its [problems].
final class FaceRejected extends FaceSaveResult {
  /// Creates the result for a face with [problems].
  const new(this.problems);

  /// What is wrong with the face; never empty.
  final Set<FaceProblem> problems;
}

/// The face was valid but storage failed with [error].
final class FaceSaveFailed extends FaceSaveResult {
  /// Creates the result for a storage failure.
  const new(this.error);

  /// What storage raised.
  final Object error;
}

Map<String, Object> _encode(Face face) => {
  'slot': face.slot.name,
  'minutes': face.minutes,
  'label': face.label,
  'ringColor': face.ringColor,
  'kind': face.kind.name,
};

Face? _decode(Object? json) {
  if (json case {
    'slot': final String slot,
    'minutes': final int minutes,
    'label': final String label,
    'ringColor': final int ringColor,
    'kind': final String kind,
  }) {
    return Face(
      slot: FaceSlot.values.byName(slot),
      minutes: minutes,
      label: label,
      ringColor: ringColor,
      kind: FaceKind.values.byName(kind),
    );
  }
  return null;
}
