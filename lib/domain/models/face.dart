import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:meta/meta.dart';

/// What one duration face of the cube shows and times.
///
/// The Clock face is not a [Face]: it has no duration and cannot be edited.
@immutable
final class Face {
  /// Creates a duration face.
  const new({
    required this.slot,
    required this.minutes,
    required this.label,
    required this.ringColor,
    required this.kind,
  });

  /// The five duration faces of a fresh install.
  static const List<Face> defaults = [
    Face(
      slot: FaceSlot.first,
      minutes: 5,
      label: '5',
      ringColor: _teal,
      kind: FaceKind.breakTime,
    ),
    Face(
      slot: FaceSlot.second,
      minutes: 15,
      label: '15',
      ringColor: _blue,
      kind: FaceKind.breakTime,
    ),
    Face(
      slot: FaceSlot.third,
      minutes: 25,
      label: '25',
      ringColor: _red,
      kind: FaceKind.focus,
    ),
    Face(
      slot: FaceSlot.fourth,
      minutes: 45,
      label: '45',
      ringColor: _orange,
      kind: FaceKind.focus,
    ),
    Face(
      slot: FaceSlot.fifth,
      minutes: 60,
      label: '60',
      ringColor: _purple,
      kind: FaceKind.focus,
    ),
  ];

  /// [faces] keyed by their slot; a later face replaces an earlier one in
  /// the same slot.
  static Map<FaceSlot, Face> bySlot(Iterable<Face> faces) => {
    for (final face in faces) face.slot: face,
  };

  /// Which side of the cube this face sits on.
  final FaceSlot slot;

  /// The session length in minutes.
  final int minutes;

  /// The text shown on the face.
  final String label;

  /// The ring colour as a 32-bit ARGB value (the domain has no Flutter
  /// `Color`).
  final int ringColor;

  /// Whether the face times focus or a break.
  final FaceKind kind;

  /// The session length.
  Duration get duration => Duration(minutes: minutes);

  /// A copy of this face with the given fields replaced.
  Face copyWith({
    FaceSlot? slot,
    int? minutes,
    String? label,
    int? ringColor,
    FaceKind? kind,
  }) => Face(
    slot: slot ?? this.slot,
    minutes: minutes ?? this.minutes,
    label: label ?? this.label,
    ringColor: ringColor ?? this.ringColor,
    kind: kind ?? this.kind,
  );

  @override
  bool operator ==(Object other) =>
      other is Face &&
      other.slot == slot &&
      other.minutes == minutes &&
      other.label == label &&
      other.ringColor == ringColor &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(slot, minutes, label, ringColor, kind);

  @override
  String toString() =>
      'Face($slot, $minutes min, "$label", '
      '0x${ringColor.toRadixString(16)}, $kind)';
}

// Ring colours of the default faces, as 32-bit ARGB values.

/// Teal: the short break.
const int _teal = 0xFF26A69A;

/// Blue: the long break.
const int _blue = 0xFF42A5F5;

/// Red: the classic 25-minute focus.
const int _red = 0xFFEF5350;

/// Orange: the 45-minute focus.
const int _orange = 0xFFFFA726;

/// Purple: the hour-long focus.
const int _purple = 0xFFAB47BC;
