import 'dart:async';
import 'dart:math' as math;

import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/face_editor/widgets/face_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Flips the front face over on its own vertical axis to its [FaceEditor]
/// while [CubeViewModel.editing], and back when editing ends, each in
/// [AppTheme.editFaceFlipDuration], or with Reduce Motion on an eased
/// [AppTheme.reducedMotionFlipDuration].
///
/// [cube] stays mounted (offstage) while the editor shows, so the cube
/// keeps its state. The editor sits outside the cube's gesture detector,
/// so its fields scroll and take taps without turning the cube.
class FaceEditorFlip extends StatefulWidget {
  /// Creates the flip for a cube of edge [size], centred in this widget.
  const new({required this.size, required this.cube, super.key});

  /// The cube's edge in logical px: the editor's size.
  final double size;

  /// The cube with its gestures, shown when no editor is.
  final Widget cube;

  @override
  State<FaceEditorFlip> createState() => _FaceEditorFlipState();
}

class _FaceEditorFlipState extends State<FaceEditorFlip>
    with SingleTickerProviderStateMixin {
  // Timed here, not scaled down by the platform, so Reduce Motion gets
  // the gentler flip it asks for rather than none.
  late final _flip = AnimationController(
    vsync: this,
    duration: AppTheme.editFaceFlipDuration,
    animationBehavior: AnimationBehavior.preserve,
  );

  /// How the flip eases: evenly, or gently in and out for Reduce Motion.
  Curve _curve = Curves.linear;

  /// The face on the editor's side, kept while flipping back.
  Face? _edited;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _flip.duration = reduceMotion
        ? AppTheme.reducedMotionFlipDuration
        : AppTheme.editFaceFlipDuration;
    _curve = reduceMotion ? AppTheme.reducedMotionCurve : Curves.linear;
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  void _follow(Face? editing) {
    if (editing != null) {
      _edited = editing;
      _flip.forward();
    } else if (_edited != null) {
      unawaited(
        _flip.reverse().whenComplete(() {
          if (mounted && !_flip.isForwardOrCompleted) {
            setState(() => _edited = null);
          }
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final editing = context.select<CubeViewModel, Face?>(
      (viewModel) => switch (viewModel.editing) {
        final slot? => viewModel.faceIn(slot),
        null => null,
      },
    );
    if ((editing != null) != _flip.isForwardOrCompleted) _follow(editing);
    return PopScope(
      canPop: editing == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) viewModel.finishEditing();
      },
      child: AnimatedBuilder(
        animation: _flip,
        builder: (context, _) => _FlipFrame(
          angle: _curve.transform(_flip.value) * math.pi,
          locked: editing != null,
          edited: _edited,
          size: widget.size,
          cube: widget.cube,
        ),
      ),
    );
  }
}

/// One frame of the flip: [cube] turned by [angle] radians, or past a
/// quarter-turn the [edited] face's editor coming round the other side.
class _FlipFrame extends StatelessWidget {
  const new({
    required this.angle,
    required this.locked,
    required this.edited,
    required this.size,
    required this.cube,
  });

  final double angle;

  /// Whether the cube ignores touches: true while an editor is open.
  final bool locked;
  final Face? edited;
  final double size;
  final Widget cube;

  @override
  Widget build(BuildContext context) {
    final showsEditor = angle > math.pi / 2;
    final edited = this.edited;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: showsEditor,
          child: IgnorePointer(
            ignoring: locked,
            child: _Turned(angle: angle, child: cube),
          ),
        ),
        if (showsEditor && edited != null)
          Center(
            child: _Turned(
              angle: angle - math.pi,
              child: FaceEditor(
                key: ValueKey(edited.slot),
                face: edited,
                size: size,
                onDone: context.read<CubeViewModel>().finishEditing,
              ),
            ),
          ),
      ],
    );
  }
}

/// [child] turned by [angle] radians about its vertical centre line, in
/// perspective. Always a [Transform], so [child] is not remounted as the
/// flip starts.
class _Turned extends StatelessWidget {
  const new({required this.angle, required this.child});

  final double angle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, AppTheme.cubePerspective)
        ..rotateY(angle),
      child: child,
    );
  }
}
