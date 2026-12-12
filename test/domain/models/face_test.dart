import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_problem.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Face.defaults', () {
    test('are five duration faces of 5, 15, 25, 45 and 60 minutes', () {
      expect(
        {for (final face in Face.defaults) face.slot: face.minutes},
        {
          FaceSlot.first: 5,
          FaceSlot.second: 15,
          FaceSlot.third: 25,
          FaceSlot.fourth: 45,
          FaceSlot.fifth: 60,
        },
      );
    });

    test('make 25, 45 and 60 focus faces and 5 and 15 break faces', () {
      expect(
        {for (final face in Face.defaults) face.minutes: face.kind},
        {
          5: FaceKind.breakTime,
          15: FaceKind.breakTime,
          25: FaceKind.focus,
          45: FaceKind.focus,
          60: FaceKind.focus,
        },
      );
    });

    test('are labelled with their minutes and carry a ring colour', () {
      for (final face in Face.defaults) {
        expect(face.label, '${face.minutes}');
        expect(face.ringColor, isNonZero);
      }
    });
  });

  test('duration is its length in minutes', () {
    expect(Face.defaults[2].duration, const Duration(minutes: 25));
  });

  test('copyWith changes only the given fields', () {
    const face = Face(
      slot: FaceSlot.third,
      minutes: 25,
      label: '25',
      ringColor: 0xFFFF0000,
      kind: FaceKind.focus,
    );

    final edited = face.copyWith(minutes: 30, label: 'Deep work');

    expect(
      edited,
      const Face(
        slot: FaceSlot.third,
        minutes: 30,
        label: 'Deep work',
        ringColor: 0xFFFF0000,
        kind: FaceKind.focus,
      ),
    );
    expect(edited, isNot(face));
  });

  test('bySlot keys faces by their slot, a later face winning', () {
    final third = Face.defaults[2];
    final edited = third.copyWith(label: 'Deep work');

    final bySlot = Face.bySlot([Face.defaults.first, third, edited]);

    expect(bySlot, {
      FaceSlot.first: Face.defaults.first,
      FaceSlot.third: edited,
    });
  });
  group('problems', () {
    final third = Face.defaults[2];

    test('a default face has none', () {
      for (final face in Face.defaults) {
        expect(face.problems, isEmpty, reason: '$face');
      }
    });

    test('minutes must be 1 to 120', () {
      expect(third.copyWith(minutes: 1).problems, isEmpty);
      expect(third.copyWith(minutes: 120).problems, isEmpty);
      expect(third.copyWith(minutes: 0).problems, {FaceProblem.minutes});
      expect(third.copyWith(minutes: 121).problems, {FaceProblem.minutes});
    });

    test('the label must be 1 to 16 characters', () {
      expect(third.copyWith(label: 'Sixteen chars ok').problems, isEmpty);
      expect(third.copyWith(label: 'Seventeen chars!!').problems, {
        FaceProblem.label,
      });
      expect(third.copyWith(label: '').problems, {FaceProblem.label});
      expect(third.copyWith(label: '   ').problems, {FaceProblem.label});
    });

    test('the ring colour must come from the palette', () {
      for (final colour in Face.palette) {
        expect(third.copyWith(ringColor: colour).problems, isEmpty);
      }
      expect(third.copyWith(ringColor: 0xFF123456).problems, {
        FaceProblem.ringColor,
      });
    });

    test('the Clock face cannot be a duration face', () {
      expect(third.copyWith(slot: FaceSlot.clock).problems, {
        FaceProblem.slot,
      });
    });

    test('lists every problem at once', () {
      expect(third.copyWith(minutes: 0, label: '').problems, {
        FaceProblem.minutes,
        FaceProblem.label,
      });
    });
  });

  test('the palette holds every default ring colour', () {
    for (final face in Face.defaults) {
      expect(Face.palette, contains(face.ringColor));
    }
  });
}
