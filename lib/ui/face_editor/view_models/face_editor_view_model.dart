import 'package:cubodoro/data/repositories/face_save_result.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_problem.dart';
import 'package:flutter/foundation.dart';

/// Makes a [FaceEditorViewModel] for [face]; wired in
/// `config/dependencies.dart`, so widgets never see the repository.
typedef CreateFaceEditor = FaceEditorViewModel Function(Face face);

/// The face editor's state: a [draft] of one duration face, edited field by
/// field and stored through [FacesRepository] on [save].
///
/// Lives only while the editor is open; nothing is stored until [save].
class FaceEditorViewModel extends ChangeNotifier {
  /// Creates an editor for [face].
  new({required Face face, required this._facesRepository}) : _draft = face;

  final FacesRepository _facesRepository;
  Face _draft;
  bool _saving = false;
  bool _saveFailed = false;

  /// The face as edited so far.
  Face get draft => _draft;

  /// What stops [draft] being saved, judged on its trimmed label.
  Set<FaceProblem> get problems => _trimmed.problems;

  /// Whether [save] would store the draft now.
  bool get canSave => !_saving && problems.isEmpty;

  /// Whether the last [save] failed in storage; cleared by the next edit
  /// or save.
  bool get saveFailed => _saveFailed;

  /// Sets the minutes, kept within [Face.minMinutes] to [Face.maxMinutes].
  ///
  /// A label that only named the old minutes (as the default labels do)
  /// is changed to name the new ones.
  void setMinutes(int minutes) {
    final clamped = minutes.clamp(Face.minMinutes, Face.maxMinutes);
    final followsMinutes = _draft.label == '${_draft.minutes}';
    _edit(
      _draft.copyWith(
        minutes: clamped,
        label: followsMinutes ? '$clamped' : null,
      ),
    );
  }

  /// Moves the minutes on by [delta] (negative to shorten).
  void stepMinutes(int delta) => setMinutes(_draft.minutes + delta);

  /// Sets the label as typed; it is trimmed when saved.
  void setLabel(String label) => _edit(_draft.copyWith(label: label));

  /// Sets the ring colour, one of [Face.palette].
  void setRingColor(int ringColor) =>
      _edit(_draft.copyWith(ringColor: ringColor));

  /// Sets whether the face times focus or a break.
  void setKind(FaceKind kind) => _edit(_draft.copyWith(kind: kind));

  /// Stores the draft with its label trimmed, returning the stored face,
  /// or null if it could not be saved ([problems] or [saveFailed]).
  Future<Face?> save() async {
    if (!canSave) return null;
    _saving = true;
    _saveFailed = false;
    notifyListeners();
    final result = await _facesRepository.saveFace(_trimmed);
    _saving = false;
    _saveFailed = result is! FaceSaved;
    notifyListeners();
    return switch (result) {
      FaceSaved(:final face) => face,
      FaceRejected() || FaceSaveFailed() => null,
    };
  }

  Face get _trimmed => _draft.copyWith(label: _draft.label.trim());

  void _edit(Face draft) {
    _draft = draft;
    _saveFailed = false;
    notifyListeners();
  }
}
