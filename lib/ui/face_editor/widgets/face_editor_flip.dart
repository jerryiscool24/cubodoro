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
/// [AppTheme.editFaceFlipDuration]. With Reduce Motion on
/// ([MediaQuery.disableAnimationsOf]) nothing turns: the cube fades out
/// and the editor fades in, and back, over an eased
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
  // the gentle fade it asks for rather than a jump.
  late final _flip = AnimationController(
    vsync: this,
    duration: AppTheme.editFaceFlipDuration,
    animationBehavior: AnimationBehavior.preserve,
  );

  /// How far the editor has faded in, when it fades rather than flips.
  late final _fadeIn = CurvedAnimation(
    parent: _flip,
    curve: AppTheme.reducedMotionCurve,
  );
  late final _fadeOut = ReverseAnimation(_fadeIn);

  /// How the flip looks at each point of [_flip]: fading (Reduce Motion)
  /// or turning over.
  _Pose Function(double t) _pose = _turning;

  /// The face on the editor's side, kept while flipping back.
  Face? _edited;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final fades = MediaQuery.disableAnimationsOf(context);
    _pose = fades ? _fading : _turning;
    _flip.duration = fades
        ? AppTheme.reducedMotionFlipDuration
        : AppTheme.editFaceFlipDuration;
  }

  /// The cube turning away over the first half of the flip, and the
  /// editor coming round the other side over the second.
  static _Pose _turning(double t) => (
    cubeAngle: t * math.pi,
    editorAngle: t * math.pi - math.pi,
    cubeOpacity: kAlwaysCompleteAnimation,
    editorOpacity: kAlwaysCompleteAnimation,
    showsCube: t <= 0.5,
    showsEditor: t > 0.5,
  );

  /// Neither turning: the cube fading out as the editor fades in.
  _Pose _fading(double t) => (
    cubeAngle: 0,
    editorAngle: 0,
    cubeOpacity: _fadeOut,
    editorOpacity: _fadeIn,
    showsCube: t < 1,
    showsEditor: t > 0,
  );

  @override
  void dispose() {
    _fadeIn.dispose();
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
          pose: _pose(_flip.value),
          locked: editing != null,
          edited: _edited,
          size: widget.size,
          cube: widget.cube,
        ),
      ),
    );
  }
}

/// How the flip looks at one point: the cube and the editor each turned by
/// an angle in radians, at an opacity, and shown or not.
typedef _Pose = ({
  double cubeAngle,
  double editorAngle,
  Animation<double> cubeOpacity,
  Animation<double> editorOpacity,
  bool showsCube,
  bool showsEditor,
});

/// One frame of the flip: [cube] and the [edited] face's editor as [pose]
/// has them.
class _FlipFrame extends StatelessWidget {
  const new({
    required this.pose,
    required this.locked,
    required this.edited,
    required this.size,
    required this.cube,
  });

  final _Pose pose;

  /// Whether the cube ignores touches: true while an editor is open.
  final bool locked;
  final Face? edited;
  final double size;
  final Widget cube;

  @override
  Widget build(BuildContext context) {
    final edited = this.edited;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: !pose.showsCube,
          child: IgnorePointer(
            ignoring: locked,
            child: FadeTransition(
              opacity: pose.cubeOpacity,
              child: _Turned(angle: pose.cubeAngle, child: cube),
            ),
          ),
        ),
        if (pose.showsEditor && edited != null)
          Center(
            child: FadeTransition(
              opacity: pose.editorOpacity,
              child: _Turned(
                angle: pose.editorAngle,
                child: FaceEditor(
                  key: ValueKey(edited.slot),
                  face: edited,
                  size: size,
                  onDone: context.read<CubeViewModel>().finishEditing,
                ),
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
