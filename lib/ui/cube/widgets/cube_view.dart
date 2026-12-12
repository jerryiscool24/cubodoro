import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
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
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Report movement from touch-down, so short swipes count in full.
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (_) => viewModel.dragStart(),
          onPanUpdate: (details) =>
              viewModel.dragUpdate(details.delta.dx, details.delta.dy),
          onPanEnd: (_) => viewModel.dragEnd(),
          child: LayoutBuilder(
            builder: (context, constraints) => Center(
              child: _Cube(
                size:
                    constraints.biggest.shortestSide *
                    AppTheme.cubeScreenFraction,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The six faces stacked in 3D, depth-sorted, back faces skipped.
class _Cube extends StatelessWidget {
  const new({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<CubeViewModel>();
    final geometry = CubeGeometry(
      orientation: viewModel.orientation,
      size: size,
    );
    return RepaintBoundary(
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
                  child: _Face(slot: slot, size: size),
                ),
              ),
          ],
        ),
      ),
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
