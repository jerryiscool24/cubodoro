import 'dart:ui' show Offset;

import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';

/// One finger drag across a cube of edge [cubeSize]: adds up how far the
/// finger has moved, locks to an [axis] once it has moved far enough, and
/// says how far that turns the cube ([CubeGestureRules]).
final class CubeDrag {
  /// Starts a drag where the finger touched down.
  new({required this.cubeSize});

  /// The edge of the cube being dragged, in logical px.
  final double cubeSize;

  Offset _travel = Offset.zero;
  FlipAxis? _axis;

  /// The axis the drag locked to, or null before it has moved
  /// [CubeGestureRules.directionLockDistance].
  FlipAxis? get axis => _axis;

  /// The finger moved by [delta] logical px (y grows downward): returns the
  /// cube's turn now. Movement across the locked axis is ignored.
  CubeTurn moveBy(Offset delta) {
    _travel += delta;
    _axis ??= CubeGestureRules.lockAxis(_travel);
    return CubeGestureRules.turnFor(_axis, _travel, cubeSize: cubeSize);
  }
}
