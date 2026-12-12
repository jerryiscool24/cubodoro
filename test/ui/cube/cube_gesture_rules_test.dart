import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// The cube's edge in these tests: half an edge is 100 px.
const _cubeSize = 200.0;

// Expected values come from the PRD's "Gesture rules" and from the front
// face's projection: turned by an angle a, its centre sits half an edge
// times sin(a) from where it rested.
void main() {
  group('lockAxis', () {
    test('waits until the finger has moved 12 px', () {
      expect(CubeGestureRules.lockAxis(const Offset(10, 5)), isNull);
      expect(CubeGestureRules.lockAxis(const Offset(-8, 8)), isNull);
    });

    test('locks to the dominant axis', () {
      expect(
        CubeGestureRules.lockAxis(const Offset(11, 5)),
        FlipAxis.horizontal,
      );
      expect(
        CubeGestureRules.lockAxis(const Offset(-4, -12)),
        FlipAxis.vertical,
      );
    });
  });

  group('turnFor', () {
    CubeTurn turn(FlipAxis? axis, Offset travel) =>
        CubeGestureRules.turnFor(axis, travel, cubeSize: _cubeSize);

    test('is at rest before an axis is locked', () {
      expect(turn(null, const Offset(40, 0)), CubeGestureRules.rest);
    });

    test('keeps the front face under the finger', () {
      // 50 px is half of half an edge: sin(30°), a third of a quarter-turn.
      final third = turn(FlipAxis.vertical, const Offset(0, -50));
      expect(third.direction, FlipDirection.up);
      expect(third.progress, closeTo(1 / 3, 1e-9));

      // 86.6 px is sin(60°) of half an edge: two thirds of a quarter-turn.
      final twoThirds = turn(FlipAxis.horizontal, const Offset(86.6025, 0));
      expect(twoThirds.direction, FlipDirection.right);
      expect(twoThirds.progress, closeTo(2 / 3, 1e-4));
    });

    test('ignores movement across the locked axis', () {
      final locked = turn(FlipAxis.horizontal, const Offset(-50, 0));
      final wobbled = turn(FlipAxis.horizontal, const Offset(-50, 80));

      expect(wobbled, locked);
      expect(locked.direction, FlipDirection.left);
    });

    test('caps the turn at a quarter-turn once the finger passes the edge', () {
      expect(turn(FlipAxis.vertical, const Offset(0, 100)).progress, 1);
      expect(turn(FlipAxis.vertical, const Offset(0, 500)), (
        direction: FlipDirection.down,
        progress: 1.0,
      ));
    });
  });

  group('alongAxis', () {
    test('measures right and up as positive', () {
      const velocity = Offset(300, -500);
      expect(CubeGestureRules.alongAxis(FlipAxis.horizontal, velocity), 300);
      expect(CubeGestureRules.alongAxis(FlipAxis.vertical, velocity), 500);
    });
  });

  group('shouldFlip', () {
    test('flips past 30% of a quarter-turn', () {
      expect(CubeGestureRules.shouldFlip(progress: 0.31, velocity: 0), isTrue);
      expect(CubeGestureRules.shouldFlip(progress: 0.29, velocity: 0), isFalse);
    });

    test('flips on a fling of 800 px/s toward the drag', () {
      expect(CubeGestureRules.shouldFlip(progress: 0.1, velocity: 800), isTrue);
      expect(
        CubeGestureRules.shouldFlip(progress: 0.9, velocity: -800),
        isFalse,
      );
    });
  });

  test('snapVelocity converts finger speed at rest to quarter-turns/s', () {
    // At rest a finger speed of half an edge per second turns the cube one
    // radian per second: 2/pi of a quarter-turn.
    expect(
      CubeGestureRules.snapVelocity(100, cubeSize: _cubeSize),
      closeTo(0.63662, 1e-5),
    );
  });
}
