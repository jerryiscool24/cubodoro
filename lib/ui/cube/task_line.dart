import 'package:flutter/widgets.dart' show StringCharacters;

/// The current task's name as a focus face shows it under the countdown:
/// a pure presentation rule, kept apart so it is tested on its own.
abstract final class TaskLine {
  /// The most characters of a name shown before it is cut.
  static const int maxLength = 20;

  /// [title] as shown: as it is up to [maxLength] characters, otherwise its
  /// first [maxLength] characters followed by "…". Characters are counted
  /// as the user sees them, so an emoji is one and is never split.
  static String of(String title) {
    final characters = title.characters;
    if (characters.length <= maxLength) return title;
    return '${characters.take(maxLength)}…';
  }
}
