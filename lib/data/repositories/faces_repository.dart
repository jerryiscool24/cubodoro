import 'dart:convert';

import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The single source of truth for the cube's five duration faces.
///
/// Faces are stored as JSON under one key. Until the user edits a face
/// nothing is stored and the defaults are returned. Editing (and so writing)
/// arrives with the face editor.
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
      final bySlot = {for (final face in decoded) face.slot: face};
      return [for (final face in Face.defaults) bySlot[face.slot] ?? face];
    } on Object catch (error) {
      // Corrupt JSON or a platform failure must never break the cube.
      debugPrint('FacesRepository: falling back to default faces ($error)');
      return Face.defaults;
    }
  }
}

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
