/// Why a `Face` cannot be saved: each value names the field that is out of
/// bounds, so the editor can point at it.
enum FaceProblem {
  /// The face sits in the Clock face's slot, which has no duration and
  /// cannot be edited.
  slot,

  /// The minutes are outside `Face.minMinutes` to `Face.maxMinutes`.
  minutes,

  /// The label is blank or longer than `Face.maxLabelLength` characters.
  label,

  /// The ring colour is not one of `Face.palette`.
  ringColor,
}
