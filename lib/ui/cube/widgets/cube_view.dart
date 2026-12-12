import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_geometry.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The one screen of the app: the cube, sized to the screen.
///
/// Forwards swipes and taps to [CubeViewModel] and draws what it exposes.
/// A tap pauses or resumes the running face.
class CubeView extends StatelessWidget {
  /// Creates the cube screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final screen = Scaffold(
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
                TapGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                      TapGestureRecognizer.new,
                      (tap) => tap.onTap = viewModel.togglePause,
                    ),
              },
              child: _PauseSemantics(
                child: Center(child: _Cube(size: size)),
              ),
            );
          },
        ),
      ),
    );
    return _ForwardLifecycle(viewModel: viewModel, child: screen);
  }
}

/// Tells [viewModel] each time the app's lifecycle state changes, so it
/// can stop ticking in the background and catch up on resume.
class _ForwardLifecycle extends StatefulWidget {
  const new({required this.viewModel, required this.child});

  final CubeViewModel viewModel;
  final Widget child;

  @override
  State<_ForwardLifecycle> createState() => _ForwardLifecycleState();
}

class _ForwardLifecycleState extends State<_ForwardLifecycle> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onStateChange: (state) => widget.viewModel.appLifecycleChanged(state),
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tells a screen reader that tapping [child] pauses or resumes the timed
/// face, while a session runs or is paused; otherwise adds nothing.
class _PauseSemantics extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final strings = AppLocalizations.of(context);
    final label = context.select<CubeViewModel, String?>(
      (viewModel) => switch (viewModel.timer) {
        TimerRunning() => strings.timerPauseAction,
        TimerPaused() => strings.timerResumeAction,
        TimerIdle() || TimerArming() || TimerFinished() => null,
      },
    );
    if (label == null) return child;
    return Semantics(
      container: true,
      // The faces keep their own nodes, so the label stays just the action.
      explicitChildNodes: true,
      button: true,
      label: label,
      onTap: viewModel.togglePause,
      child: child,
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

/// The six faces stacked in 3D, depth-sorted, back faces skipped.
///
/// Rebuilds every frame of a drag or snap, but only to move the faces: each
/// face's content is built once and reused (see [_CubeState._faceFor]), so a
/// frame costs transforms, not text layout or painting.
class _Cube extends StatefulWidget {
  const new({required this.size});

  final double size;

  @override
  State<_Cube> createState() => _CubeState();
}

class _CubeState extends State<_Cube> {
  /// Each face's content for the current size. Returning the same widget
  /// instance each frame lets Flutter skip rebuilding it; its own
  /// [RepaintBoundary] keeps its painting while the transform above changes.
  final _faces = <FaceSlot, Widget>{};

  @override
  void didUpdateWidget(_Cube oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.size != widget.size) _faces.clear();
  }

  // A method, not a widget class: the point is to hand back the very same
  // instance every frame, which only a cache in this state can do.
  Widget _faceFor(FaceSlot slot) => _faces.putIfAbsent(
    slot,
    () => RepaintBoundary(
      child: _Face(slot: slot, size: widget.size),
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
            color: Colors.black.withValues(alpha: shade),
            borderRadius: AppTheme.faceRadius(size),
          ),
    child: child,
  );
}

/// The face in [slot]: the Clock face or a duration face.
///
/// Rebuilds only when its own face, upright turn or timer state changes,
/// not on every frame the cube moves. While its face is timed, the ring
/// follows [CubeViewModel.ringLit] by repainting alone, and the digits
/// rebuild only when [CubeViewModel.remaining] ticks over a second.
class _Face extends StatelessWidget {
  const new({required this.slot, required this.size});

  final FaceSlot slot;
  final double size;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final (face, quarterTurns, timer) = context
        .select<CubeViewModel, (Face?, int, TimerState?)>(
          (viewModel) => (
            viewModel.faceIn(slot),
            viewModel.uprightQuarterTurns(slot),
            viewModel.timer.face?.slot == slot ? viewModel.timer : null,
          ),
        );
    if (face == null) {
      return FaceWidget(
        label: AppLocalizations.of(context).clockFace,
        size: size,
        quarterTurns: quarterTurns,
      );
    }
    FaceWidget faceShowing(
      Duration time, {
      ValueListenable<double>? ringLit,
      String? status,
      bool paused = false,
    }) => FaceWidget(
      label: face.label,
      size: size,
      ringColor: Color(face.ringColor),
      time: time,
      ringLit: ringLit,
      status: status,
      paused: paused,
      quarterTurns: quarterTurns,
    );
    return switch (timer) {
      null || TimerIdle() => faceShowing(face.duration),
      TimerArming() => faceShowing(
        face.duration,
        ringLit: viewModel.ringLit,
        status: AppLocalizations.of(context).timerStarting,
      ),
      TimerRunning() => ValueListenableBuilder<Duration>(
        valueListenable: viewModel.remaining,
        builder: (context, remaining, _) =>
            faceShowing(remaining, ringLit: viewModel.ringLit),
      ),
      TimerPaused() => faceShowing(
        viewModel.remaining.value,
        ringLit: viewModel.ringLit,
        status: AppLocalizations.of(context).timerPaused,
        paused: true,
      ),
      TimerFinished() => faceShowing(Duration.zero),
    };
  }
}
