import 'dart:async';

import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/ui/cube/view_models/cube_faces.dart';
import 'package:cubodoro/ui/cube/view_models/cube_turner.dart';
import 'package:cubodoro/ui/cube/view_models/timer_controller.dart';

/// What a long-press on the cube means (#21, #22): on the Clock face at
/// rest it asks for the settings sheet; on a duration face at rest with no
/// session running or paused on it, it opens the face's editor. Owned by
/// `CubeViewModel`.
class CubeLongPress {
  /// Decides from where the [_turner] rests, the [_faces] and the
  /// [_timer].
  new({required this._turner, required this._faces, required this._timer});

  final CubeTurner _turner;
  final CubeFaces _faces;
  final TimerController _timer;
  final _settingsRequested = StreamController<void>.broadcast();

  FaceSlot get _activeFace => _turner.orientation.activeFace;

  /// Whether the cube is at rest with no finger on it and no editor open.
  bool get isAtRest => _turner.isIdle && _faces.editing == null;

  /// Whether a session is running or paused, on whichever face.
  bool get _inSession =>
      _timer.state is TimerRunning || _timer.state is TimerPaused;

  /// Whether a long-press would open the active face's editor: it is a
  /// duration face, the cube is at rest, and no session is running or
  /// paused.
  bool get canEdit =>
      isAtRest && _faces.faceIn(_activeFace) != null && !_inSession;

  /// Whether the Clock face is in front, the cube is at rest and no
  /// session runs. A locked session runs on with the Clock face in front
  /// (`LockedFocus`), where a long-press is the start of ending it.
  bool get isClockAtRest =>
      isAtRest && _activeFace == FaceSlot.clock && !_inSession;

  /// Fires each time a long-press asks for the settings sheet.
  Stream<void> get settingsRequested => _settingsRequested.stream;

  /// The cube was long-pressed: on the Clock face asks for the settings
  /// sheet ([isClockAtRest]); on a duration face opens its editor
  /// ([canEdit], [CubeFaces.startEditing]). Does nothing otherwise.
  void longPress() {
    if (isClockAtRest) {
      _settingsRequested.add(null);
    } else if (canEdit) {
      _faces.startEditing(_activeFace);
    }
  }

  /// Asks for the settings sheet if the Clock face is in front and the
  /// cube at rest, even while a locked session runs on, so Focus lock can
  /// always be turned off.
  void openSettings() {
    if (isAtRest && _activeFace == FaceSlot.clock) _settingsRequested.add(null);
  }

  /// Stops [settingsRequested].
  void dispose() => unawaited(_settingsRequested.close());
}
