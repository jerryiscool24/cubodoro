import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Forwards long-presses, drags and taps on [child], a cube of edge
/// [size], to [CubeViewModel], and when a finger is down on it, which ends
/// a locked focus session once held long enough.
class CubeGestures extends StatelessWidget {
  /// Creates the gestures for a cube of edge [size] drawn by [child].
  const new({required this.size, required this.child, super.key});

  /// The cube's edge, in logical px.
  final double size;

  /// The cube.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final lockedFocus = viewModel.lockedFocus;
    final gestures = RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      // CubeSemantics offers these gestures to a screen reader.
      excludeFromSemantics: true,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: AppTheme.longPressDuration,
              ),
              (press) => press.onLongPress = viewModel.longPress,
            ),
        PanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
              PanGestureRecognizer.new,
              (pan) => _configureDrag(pan, viewModel, size),
            ),
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (tap) => tap.onTap = viewModel.togglePause,
            ),
      },
      child: child,
    );
    return Listener(
      onPointerDown: (_) => lockedFocus.holdStart(),
      onPointerUp: (_) => lockedFocus.holdCancel(),
      onPointerCancel: (_) => lockedFocus.holdCancel(),
      child: gestures,
    );
  }
}

/// Wires [pan] to [viewModel] for a cube of edge [size].
void _configureDrag(
  PanGestureRecognizer pan,
  CubeViewModel viewModel,
  double size,
) {
  pan
    // Win the gesture once the finger moves the direction-lock distance, not
    // the platform's larger pan slop (36 px), so the cube turns from 12 px.
    ..gestureSettings = _cubeDragSettings
    // Report movement from touch-down, so the turn tracks the finger 1:1
    // from where it landed.
    ..dragStartBehavior = DragStartBehavior.down
    ..onStart = ((_) => viewModel.dragStart(cubeSize: size))
    ..onUpdate = ((details) => viewModel.dragUpdate(details.delta))
    ..onEnd = ((details) => viewModel.dragEnd(details.velocity.pixelsPerSecond))
    ..onCancel = viewModel.dragCancel;
}

/// Pan slop is twice the touch slop, so this makes a pan start after the
/// finger moves [CubeGestureRules.directionLockDistance].
const _cubeDragSettings = DeviceGestureSettings(
  touchSlop: CubeGestureRules.directionLockDistance / 2,
);
