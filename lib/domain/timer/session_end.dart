import 'package:cubodoro/domain/models/face_kind.dart';

/// What the end of a session means for the user: the one place a face's
/// kind decides how its end is announced, by vibration and notification.
enum SessionEnd {
  /// A focus session ended: time for a break.
  focusOver,

  /// A break ended: time to focus.
  breakOver;

  /// How a session on a face of [kind] ends.
  static SessionEnd of(FaceKind kind) => switch (kind) {
    FaceKind.focus => focusOver,
    FaceKind.breakTime => breakOver,
  };
}
