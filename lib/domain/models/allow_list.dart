import 'package:meta/meta.dart';

/// The apps the user lets through Focus lock, as picked in the system's app
/// picker.
///
/// The system never says which apps they are, only how many.
@immutable
final class AllowList {
  /// Creates the list the platform encoded as [selection].
  const new({required this.selection, required this.count});

  /// The most apps the system lets a lock except.
  static const maxApps = 50;

  /// The picked apps as the platform encoded them. Only the device they
  /// were picked on can read it.
  final String selection;

  /// How many apps were picked.
  final int count;

  /// Whether there are more apps than a lock can except ([maxApps]).
  bool get isTooLong => count > maxApps;

  /// This list with the given values in place of its own.
  AllowList copyWith({String? selection, int? count}) => AllowList(
    selection: selection ?? this.selection,
    count: count ?? this.count,
  );

  @override
  bool operator ==(Object other) =>
      other is AllowList &&
      other.selection == selection &&
      other.count == count;

  @override
  int get hashCode => Object.hash(selection, count);

  @override
  String toString() => 'AllowList($count apps)';
}
