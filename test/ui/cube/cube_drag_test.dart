import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/ui/cube/cube_drag.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('does not turn or lock before the lock distance', () {
    final drag = CubeDrag(cubeSize: 200);

    expect(drag.moveBy(const Offset(-5, 0)), CubeGestureRules.rest);
    expect(drag.axis, isNull);
  });

  test('adds up movement, locks to its axis and turns along it', () {
    final drag = CubeDrag(cubeSize: 200)..moveBy(const Offset(-10, 0));

    final turn = drag.moveBy(const Offset(-40, 30));

    expect(drag.axis, FlipAxis.horizontal);
    expect(turn.direction, FlipDirection.left);
    // 50 px on a 200 px cube turns it by asin(0.5): a third of a quarter-turn.
    expect(turn.progress, closeTo(1 / 3, 0.001));
  });
}
