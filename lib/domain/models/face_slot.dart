/// The fixed identity of each of the cube's six faces.
///
/// A slot never moves on the cube: the Clock face and the five duration faces
/// each own one side. What a duration slot shows (minutes, label, colour) comes
/// from its `Face`.
enum FaceSlot {
  /// The Clock face: the neutral, non-running face shown on a fresh install.
  clock,

  /// The first duration face (5 minutes by default).
  first,

  /// The second duration face (15 minutes by default).
  second,

  /// The third duration face (25 minutes by default).
  third,

  /// The fourth duration face (45 minutes by default).
  fourth,

  /// The fifth duration face (60 minutes by default).
  fifth,
}
