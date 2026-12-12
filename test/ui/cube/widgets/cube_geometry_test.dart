import 'dart:math' as math;

import 'package:cubodoro/domain/cube/cube_orientation.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/cube/widgets/cube_geometry.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const size = 300.0;

  test('at rest only the active face is drawn', () {
    final geometry = CubeGeometry(
      orientation: CubeOrientation.initial.flip(FlipDirection.up),
      size: size,
    );

    expect(geometry.visibleFaces, [FaceSlot.third]);
  });

  test('the resting front face sits flat in the screen at its own size', () {
    final transform = CubeGeometry(
      orientation: CubeOrientation.initial,
      size: size,
    ).transformOf(FaceSlot.clock);

    // Transform maps the widget's centre-relative coordinates.
    expect(
      MatrixUtils.transformPoint(transform, const Offset(150, -150)),
      offsetMoreOrLessEquals(const Offset(150, -150)),
    );
  });

  group('part-way through a turn', () {
    // A 30° turn to the right: the Clock face swings right and the face on
    // the cube's left (second) comes into view.
    final geometry = CubeGeometry(
      orientation: CubeOrientation.initial,
      size: size,
      turn: Matrix4.rotationY(math.pi / 6),
    );

    test('draws the two faces turned toward the viewer, farther first', () {
      expect(geometry.visibleFaces, [FaceSlot.second, FaceSlot.clock]);
    });

    test('skips faces turned away and edge-on faces', () {
      expect(geometry.visibleFaces, isNot(contains(FaceSlot.fifth)));
      expect(geometry.visibleFaces, isNot(contains(FaceSlot.first)));
      expect(geometry.visibleFaces, isNot(contains(FaceSlot.third)));
    });

    test('places the turning face where the turn carries it', () {
      final clock = geometry.transformOf(FaceSlot.clock);
      final centre = MatrixUtils.transformPoint(clock, Offset.zero);

      expect(centre.dx, greaterThan(0), reason: 'the Clock swings right');
    });
  });

  group('a drag turn', () {
    for (final direction in FlipDirection.values) {
      test(
        'a full turn ${direction.name} shows the face that flip lands on',
        () {
          final geometry = CubeGeometry(
            orientation: CubeOrientation.initial,
            size: size,
            turn: CubeGeometry.dragTurn(direction, 1),
          );

          expect(geometry.visibleFaces, [
            CubeOrientation.initial.flip(direction).activeFace,
          ]);
        },
      );
    }

    test('turns by progress times a quarter-turn', () {
      final geometry = CubeGeometry(
        orientation: CubeOrientation.initial,
        size: size,
        turn: CubeGeometry.dragTurn(FlipDirection.right, 1 / 3),
      );

      expect(geometry.facing(FaceSlot.clock), closeTo(math.sqrt(3) / 2, 1e-9));
    });
  });

  group('face shade', () {
    test('is clear for a face straight on', () {
      final geometry = CubeGeometry(
        orientation: CubeOrientation.initial,
        size: size,
      );

      expect(geometry.shadeOf(FaceSlot.clock), 0);
    });

    test('darkens a face as it turns away', () {
      double shadeAt(double progress) => CubeGeometry(
        orientation: CubeOrientation.initial,
        size: size,
        turn: CubeGeometry.dragTurn(FlipDirection.up, progress),
      ).shadeOf(FaceSlot.clock);

      expect(shadeAt(0.2), greaterThan(0));
      expect(shadeAt(0.6), greaterThan(shadeAt(0.2)));
      expect(shadeAt(1), lessThanOrEqualTo(1));
    });

    test('brightens the incoming face as it turns in', () {
      double shadeAt(double progress) => CubeGeometry(
        orientation: CubeOrientation.initial,
        size: size,
        turn: CubeGeometry.dragTurn(FlipDirection.up, progress),
      ).shadeOf(FaceSlot.third);

      expect(shadeAt(0.8), lessThan(shadeAt(0.3)));
    });
  });
}
