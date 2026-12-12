/// The screen axis a swipe runs along.
enum FlipAxis {
  /// Left and right: the cube turns about the screen's vertical axis.
  horizontal,

  /// Up and down: the cube turns about the screen's horizontal axis.
  vertical,
}

/// The direction of a swipe that flips the cube a quarter-turn.
///
/// The face toward the viewer moves the way the finger moves: swiping up
/// rolls it away to the top and brings the bottom face into view.
///
/// Everything that depends on the direction (its axis, its sign and the
/// quarter-turn it applies) is answered here, so callers never switch on it.
enum FlipDirection {
  /// Finger moves toward the top of the screen.
  up(FlipAxis.vertical, 1),

  /// Finger moves toward the bottom of the screen.
  down(FlipAxis.vertical, -1),

  /// Finger moves toward the left of the screen.
  left(FlipAxis.horizontal, -1),

  /// Finger moves toward the right of the screen.
  right(FlipAxis.horizontal, 1);

  new(this.axis, this.sign);

  /// The direction along [axis] that [travel] points: positive travel is
  /// right (horizontal) or up (vertical).
  static FlipDirection along(FlipAxis axis, double travel) => switch (axis) {
    FlipAxis.horizontal => travel > 0 ? right : left,
    FlipAxis.vertical => travel > 0 ? up : down,
  };

  /// The screen axis this swipe runs along.
  final FlipAxis axis;

  /// 1 for right and up, -1 for left and down.
  final int sign;

  /// [value], measured positive right or up, as a value toward this
  /// direction: negative when it points the other way.
  double towards(double value) => sign * value;

  /// The sign of the right-handed rotation, about the screen's y axis
  /// (horizontal) or x axis (vertical), that carries the face toward the
  /// viewer the way the finger moves.
  int get rotationSign => switch (axis) {
    FlipAxis.horizontal => sign,
    FlipAxis.vertical => -sign,
  };

  /// The quarter-turn this flip applies, in viewer coordinates (x right,
  /// y up, z toward the viewer), as row-major integer 3×3 matrix entries.
  List<int> get quarterTurn {
    final s = rotationSign;
    return switch (axis) {
      FlipAxis.horizontal => [0, 0, s, 0, 1, 0, -s, 0, 0],
      FlipAxis.vertical => [1, 0, 0, 0, 0, -s, 0, s, 0],
    };
  }
}
