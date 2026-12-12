/// Whether a duration face times focused work or a break.
enum FaceKind {
  /// A focus round; only completed focus rounds count toward the daily goal.
  focus,

  /// A break between focus rounds. (`break` is a Dart keyword.)
  breakTime,
}
