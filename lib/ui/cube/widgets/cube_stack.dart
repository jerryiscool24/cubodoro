import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_face.dart';
import 'package:cubodoro/ui/cube/widgets/cube_geometry.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The six faces stacked in 3D, depth-sorted, back faces skipped.
///
/// Rebuilds every frame of a drag or snap, but only to move the faces: each
/// face's content is built once and reused (see
/// [_CubeStackState._faceFor]), so a frame costs transforms, not text layout
/// or painting.
class CubeStack extends StatefulWidget {
  /// Creates the cube of edge [size].
  const new({required this.size, super.key});

  /// The cube's edge in logical px.
  final double size;

  @override
  State<CubeStack> createState() => _CubeStackState();
}

class _CubeStackState extends State<CubeStack> {
  /// Each face's content for the current size. Returning the same widget
  /// instance each frame lets Flutter skip rebuilding it; its own
  /// [RepaintBoundary] keeps its painting while the transform above changes.
  final _faces = <FaceSlot, Widget>{};

  @override
  void didUpdateWidget(CubeStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.size != widget.size) _faces.clear();
  }

  // A method, not a widget class: the point is to hand back the very same
  // instance every frame, which only a cache in this state can do.
  Widget _faceFor(FaceSlot slot) => _faces.putIfAbsent(
    slot,
    () => RepaintBoundary(
      child: CubeFace(slot: slot, size: widget.size),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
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
        lift: viewModel.hopHeight * size,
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
                      child: _faceFor(slot),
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
/// lands, and lifts it [lift] logical px as it hops.
///
/// Always in the tree, so the faces are not rebuilt when a landing or hop
/// starts or ends. At rest the scale is 1 and the lift 0, which paints
/// exactly as [child] alone.
class _Squash extends StatelessWidget {
  const new({required this.scale, required this.lift, required this.child});

  final ({double x, double y}) scale;
  final double lift;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform(
    alignment: Alignment.center,
    transform: Matrix4.translationValues(0, -lift, 0)
      ..scaleByDouble(scale.x, scale.y, 1, 1),
    child: child,
  );
}

/// Darkens [child] by [shade] (0 clear, 1 black) so faces dim as they turn
/// away. Paints nothing when [shade] is 0, as for the face at rest, but keeps
/// the same widget shape so [child] is never remounted as a turn starts.
class _Shade extends StatelessWidget {
  const new({required this.shade, required this.size, required this.child});

  final double shade;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: shade <= 0
        ? const BoxDecoration()
        : BoxDecoration(
            color: AppTheme.cubeEdgeShadeColor.withValues(alpha: shade),
            borderRadius: AppTheme.faceRadius(size),
          ),
    child: child,
  );
}
