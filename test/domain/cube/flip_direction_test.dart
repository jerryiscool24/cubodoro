import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('left and right swipes run along the horizontal axis', () {
    expect(FlipDirection.left.axis, FlipAxis.horizontal);
    expect(FlipDirection.right.axis, FlipAxis.horizontal);
    expect(FlipDirection.up.axis, FlipAxis.vertical);
    expect(FlipDirection.down.axis, FlipAxis.vertical);
  });

  test('along picks the direction from the sign of travel on an axis', () {
    expect(FlipDirection.along(FlipAxis.horizontal, 3), FlipDirection.right);
    expect(FlipDirection.along(FlipAxis.horizontal, -3), FlipDirection.left);
    expect(FlipDirection.along(FlipAxis.vertical, 3), FlipDirection.up);
    expect(FlipDirection.along(FlipAxis.vertical, -3), FlipDirection.down);
  });

  test('towards turns a right-or-up value into one toward the direction', () {
    expect(FlipDirection.right.towards(5), 5);
    expect(FlipDirection.up.towards(5), 5);
    expect(FlipDirection.left.towards(5), -5);
    expect(FlipDirection.down.towards(-5), 5);
  });

  test('each quarter-turn carries the front face the way the finger moves', () {
    // The turn's last column: where (0, 0, 1), the face toward the viewer,
    // ends up.
    (int, int, int) front(FlipDirection direction) {
      final m = direction.quarterTurn;
      return (m[2], m[5], m[8]);
    }

    expect(front(FlipDirection.up), (0, 1, 0));
    expect(front(FlipDirection.down), (0, -1, 0));
    expect(front(FlipDirection.left), (-1, 0, 0));
    expect(front(FlipDirection.right), (1, 0, 0));
  });
}
