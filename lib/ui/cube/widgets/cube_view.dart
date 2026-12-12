import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_geometry.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The one screen of the app: the cube, sized to the screen.
///
/// Forwards swipes to [CubeViewModel] and draws what it exposes.
class CubeView extends StatelessWidget {
  /// Creates the cube screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size =
                constraints.biggest.shortestSide * AppTheme.cubeScreenFraction;
            return RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: {
                PanGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                      PanGestureRecognizer.new,
                      (pan) => _configureDrag(pan, viewModel, size),
                    ),
              },
              child: Center(child: _Cube(size: size)),
            );
          },
        ),
      ),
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
    ..onUpdate = ((details) =>
        viewModel.dragUpdate(details.delta.dx, details.delta.dy))
    ..onEnd = ((details) => viewModel.dragEnd(
      details.velocity.pixelsPerSecond.dx,
      details.velocity.pixelsPerSecond.dy,
    ))
    ..onCancel = viewModel.dragCancel;
}

/// Pan slop is twice the touch slop, so this makes a pan start after the
/// finger moves [CubeGestureRules.directionLockDistance].
const _cubeDragSettings = DeviceGestureSettings(
  touchSlop: CubeGestureRules.directionLockDistance / 2,
);

/// The six faces stacked in 3D, depth-sorted, back faces skipped.
class _Cube extends StatelessWidget {
  const new({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<CubeViewModel>();
    final direction = viewModel.dragDirection;
    final geometry = CubeGeometry(
      orientation: viewModel.orientation,
      size: size,
      turn: direction == null
          ? null
          : CubeGeometry.dragTurn(direction, viewModel.dragProgress),
    );
    return RepaintBoundary(
      child: _Squash(
        scale: viewModel.squashScale,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            children: [
              for (final slot in geometry.visibleFaces)
                Positioned.fill(
                  key: ValueKey(slot),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: geometry.transformOf(slot),
                    child: _Shade(
                      shade: geometry.shadeOf(slot),
                      size: size,
                      child: _Face(slot: slot, size: size),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Squashes and stretches [child] about its centre by [scale] as the cube
/// lands.
///
/// Always in the tree, so the faces are not rebuilt when a landing starts or
/// ends. At rest the scale is 1, which paints exactly as [child] alone.
class _Squash extends StatelessWidget {
  const new({required this.scale, required this.child});

  final ({double x, double y}) scale;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Transform.scale(scaleX: scale.x, scaleY: scale.y, child: child);
}

/// Darkens [child] by [shade] (0 clear, 1 black) so faces dim as they turn
/// away. Adds nothing when [shade] is 0, as for the face at rest.
class _Shade extends StatelessWidget {
  const new({required this.shade, required this.size, required this.child});

  final double shade;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (shade <= 0) return child;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: shade),
        borderRadius: BorderRadius.circular(size * AppTheme.faceCornerFraction),
      ),
      child: child,
    );
  }
}

/// The face in [slot]: the Clock face or a duration face.
class _Face extends StatelessWidget {
  const new({required this.slot, required this.size});

  final FaceSlot slot;
  final double size;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<CubeViewModel>();
    final face = viewModel.faceIn(slot);
    return FaceWidget(
      label: face?.label ?? AppLocalizations.of(context).clockFace,
      size: size,
      ringColor: face == null ? null : Color(face.ringColor),
      quarterTurns: viewModel.orientation.uprightQuarterTurns(slot),
    );
  }
}
