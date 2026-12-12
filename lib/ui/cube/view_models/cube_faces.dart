import 'dart:async';

import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';
import 'package:flutter/foundation.dart';

/// The cube's duration faces and which one's editor is open (#21). Owned
/// by `CubeViewModel`.
///
/// Shows [Face.defaults] until the faces load from the [FacesRepository],
/// which starts when this is created. An open editor leaves its face idle
/// on the [TimerController]; a face that was arming when its editor opened
/// arms afresh when it closes, as if the cube had just landed on it.
class CubeFaces extends ChangeNotifier {
  /// Creates the faces and starts loading them.
  new({required this._facesRepository, required this._timer}) {
    unawaited(reload());
  }

  final FacesRepository _facesRepository;
  final TimerController _timer;
  Map<FaceSlot, Face> _faces = Face.bySlot(Face.defaults);
  FaceSlot? _editing;
  bool _rearm = false;
  bool _disposed = false;

  /// The duration face in [slot], or null for the Clock face.
  Face? faceIn(FaceSlot slot) => _faces[slot];

  /// Every duration face.
  Iterable<Face> get all => _faces.values;

  /// The face whose editor is open, or null when none is.
  FaceSlot? get editing => _editing;

  /// Opens the editor of the face in [slot]: an arm is cancelled, a
  /// finished session cleared.
  void startEditing(FaceSlot slot) {
    _rearm = _timer.state is TimerArming;
    _timer.arm(null);
    _editing = slot;
    notifyListeners();
  }

  /// Closes the open editor, keeping [saved] if it is the edited face's,
  /// and re-arms the face if it was arming. Does nothing if none is open.
  void finishEditing(Face? saved) {
    final slot = _editing;
    if (slot == null) return;
    if (saved != null && saved.slot == slot) {
      _faces = {..._faces, slot: saved};
    }
    _editing = null;
    notifyListeners();
    if (_rearm) _timer.arm(faceIn(slot));
    _rearm = false;
  }

  /// Loads the stored values again, as after a backup replaced them.
  Future<void> reload() async {
    final faces = await _facesRepository.loadFaces();
    if (_disposed) return;
    _faces = Face.bySlot(faces);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
