import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/face_save_result.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:flutter/foundation.dart';

/// The single source of truth for the cube's five duration faces.
///
/// Until the user edits a face nothing is stored for it and its default is
/// returned. [saveFace] is the only writer, and it stores only valid faces.
class FacesRepository {
  /// Creates the repository over the app's [_database].
  const new({required this._database});

  final DatabaseService _database;

  /// The five duration faces, one per slot, in slot order.
  ///
  /// Slots with nothing stored keep their defaults. An unreadable database
  /// falls back to the defaults rather than failing the cube.
  Future<List<Face>> loadFaces() async {
    try {
      final bySlot = Face.bySlot(await _database.faces());
      return [for (final face in Face.defaults) bySlot[face.slot] ?? face];
    } on Object catch (error) {
      // A database failure must never break the cube.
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
      await _database.putFace(face);
      return FaceSaved(face);
    } on Object catch (error) {
      debugPrint('FacesRepository: could not save $face ($error)');
      return FaceSaveFailed(error);
    }
  }
}
