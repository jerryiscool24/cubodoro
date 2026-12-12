import 'dart:math';

import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/cube/int_vector3.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CubeOrientation', () {
    test('starts with the Clock face toward the viewer', () {
      expect(CubeOrientation.initial.activeFace, FaceSlot.clock);
    });

    group('one flip from the start brings the face on the far side', () {
      // Swiping up rolls the bottom face up into view, and so on.
      const expected = {
        FlipDirection.up: FaceSlot.third,
        FlipDirection.down: FaceSlot.fourth,
        FlipDirection.left: FaceSlot.first,
        FlipDirection.right: FaceSlot.second,
      };
      for (final MapEntry(key: direction, value: face) in expected.entries) {
        test('$direction shows $face', () {
          expect(CubeOrientation.initial.flip(direction).activeFace, face);
        });
      }
    });

    test('two flips the same way show the far side of the cube', () {
      for (final direction in FlipDirection.values) {
        final turned = CubeOrientation.initial.flip(direction).flip(direction);
        expect(turned.activeFace, FaceSlot.fifth, reason: '$direction');
      }
    });

    test('four flips the same way return to the start', () {
      for (final direction in FlipDirection.values) {
        var orientation = CubeOrientation.initial;
        for (var i = 0; i < 4; i++) {
          orientation = orientation.flip(direction);
        }
        expect(orientation, CubeOrientation.initial, reason: '$direction');
      }
    });

    test('a flip followed by its opposite returns to the start', () {
      const opposites = {
        FlipDirection.up: FlipDirection.down,
        FlipDirection.down: FlipDirection.up,
        FlipDirection.left: FlipDirection.right,
        FlipDirection.right: FlipDirection.left,
      };
      final start = CubeOrientation.initial
          .flip(FlipDirection.up)
          .flip(FlipDirection.left);
      for (final MapEntry(key: direction, value: opposite)
          in opposites.entries) {
        expect(
          start.flip(direction).flip(opposite),
          start,
          reason: '$direction then $opposite',
        );
      }
    });

    test('a known sequence lands on the expected face', () {
      // Up rolls the Clock onto the top; left shows the right-hand face and
      // only spins the Clock in place on top; down then brings the Clock back.
      final afterUpLeft = CubeOrientation.initial
          .flip(FlipDirection.up)
          .flip(FlipDirection.left);
      expect(afterUpLeft.activeFace, FaceSlot.first);

      expect(afterUpLeft.flip(FlipDirection.down).activeFace, FaceSlot.clock);
    });
  });

  group('every landed face reads upright (FR-4)', () {
    test('on the start orientation', () {
      expect(_screenUpOfContent(CubeOrientation.initial), IntVector3.up);
    });

    test('after a flip that turns a face on its side', () {
      // Up then left: the Clock now lies on top, rolled sideways; flipping
      // down brings it back and its content must still read upright.
      final landed = CubeOrientation.initial
          .flip(FlipDirection.up)
          .flip(FlipDirection.left)
          .flip(FlipDirection.down);

      expect(_screenUpOfContent(landed), IntVector3.up);
    });

    test('after 1,000 random flip sequences (seeded)', () {
      final random = Random(20261212);
      for (var sequence = 0; sequence < 1000; sequence++) {
        var orientation = CubeOrientation.initial;
        final length = 1 + random.nextInt(30);
        final flips = <FlipDirection>[];
        for (var i = 0; i < length; i++) {
          final direction =
              FlipDirection.values[random.nextInt(FlipDirection.values.length)];
          flips.add(direction);
          final incoming = orientation.flip(direction).activeFace;
          final turnsBefore = orientation.uprightQuarterTurns(incoming);
          orientation = orientation.flip(direction);

          expect(
            _screenUpOfContent(orientation),
            IntVector3.up,
            reason: 'sequence $sequence: $flips',
          );
          expect(
            orientation.uprightQuarterTurns(incoming),
            turnsBefore,
            reason:
                'sequence $sequence: $flips: the incoming face must already '
                'be upright before it lands, so it does not jump on landing',
          );
        }
      }
    });
  });

  group('flipsToFront', () {
    test('needs no flips for the face already in front', () {
      expect(CubeOrientation.initial.flipsToFront(FaceSlot.clock), isEmpty);
    });

    test('takes one flip to a neighbouring face', () {
      expect(CubeOrientation.initial.flipsToFront(FaceSlot.first), [
        FlipDirection.left,
      ]);
    });

    test('takes two flips to the far side', () {
      expect(
        CubeOrientation.initial.flipsToFront(FaceSlot.fifth),
        hasLength(2),
      );
    });

    test('brings any face to front upright in at most two flips, from every '
        'orientation', () {
      final orientations = _allOrientations();
      expect(orientations, hasLength(24));
      for (final start in orientations) {
        for (final target in FaceSlot.values) {
          final flips = start.flipsToFront(target);
          final landed = flips.fold(start, (o, d) => o.flip(d));

          expect(flips.length, lessThanOrEqualTo(2), reason: '$start $target');
          expect(landed.activeFace, target, reason: '$start $flips');
          expect(
            _screenUpOfContent(landed),
            IntVector3.up,
            reason: '$start $flips',
          );
        }
      }
    });
  });
}

/// Every orientation the cube can rest in, found by flipping from the start.
Set<CubeOrientation> _allOrientations() {
  final seen = {CubeOrientation.initial};
  var frontier = [CubeOrientation.initial];
  while (frontier.isNotEmpty) {
    frontier = [
      for (final orientation in frontier)
        for (final direction in FlipDirection.values)
          if (seen.add(orientation.flip(direction)))
            orientation.flip(direction),
    ];
  }
  return seen;
}

/// Where the active face's content "up" points on screen once the face's
/// upright quarter-turns are applied.
///
/// The face's own up axis is turned clockwise (as seen by the viewer) one
/// quarter at a time, the way `RotatedBox` turns content.
IntVector3 _screenUpOfContent(CubeOrientation orientation) {
  final face = orientation.activeFace;
  var up = orientation.upOf(face);
  for (var i = 0; i < orientation.uprightQuarterTurns(face); i++) {
    up = IntVector3(up.y, -up.x, up.z);
  }
  return up;
}
