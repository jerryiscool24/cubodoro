/// The direction of a swipe that flips the cube a quarter-turn.
///
/// The face toward the viewer moves the way the finger moves: swiping up
/// rolls it away to the top and brings the bottom face into view.
enum FlipDirection {
  /// Finger moves toward the top of the screen.
  up,

  /// Finger moves toward the bottom of the screen.
  down,

  /// Finger moves toward the left of the screen.
  left,

  /// Finger moves toward the right of the screen.
  right,
}
