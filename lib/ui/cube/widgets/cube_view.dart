import 'dart:async';

import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_stack.dart';
import 'package:cubodoro/ui/face_editor/widgets/face_editor_flip.dart';
import 'package:cubodoro/ui/settings/widgets/settings_sheet.dart';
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
  Widget build(BuildContext context) => _ForwardLifecycle(
    child: _ForwardMotion(
      child: _ShowSettings(
        child: Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size =
                    constraints.biggest.shortestSide *
                    AppTheme.cubeScreenFraction;
                return FaceEditorFlip(
                  size: size,
                  cube: _CubeGestures(
                    size: size,
                    child: _PauseSemantics(
                      child: _LongPressSemantics(
                        child: Center(child: CubeStack(size: size)),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

/// Forwards long-presses, drags and taps on [child], a cube of edge
/// [size], to [CubeViewModel].
class _CubeGestures extends StatelessWidget {
  const new({required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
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
  }
}

/// Slides up the [SettingsSheet] each time [CubeViewModel] asks for it
/// ([CubeViewModel.settingsRequested]).
class _ShowSettings extends StatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  State<_ShowSettings> createState() => _ShowSettingsState();
}

class _ShowSettingsState extends State<_ShowSettings> {
  late final StreamSubscription<void> _requests;

  @override
  void initState() {
    super.initState();
    _requests = context.read<CubeViewModel>().settingsRequested.listen((_) {
      if (mounted) unawaited(SettingsSheet.show(context));
    });
  }

  @override
  void dispose() {
    unawaited(_requests.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tells a screen reader what long-pressing [child] does: opens the
/// settings on the Clock face ([CubeViewModel.canOpenSettings]) or edits a
/// duration face ([CubeViewModel.canEdit]). Adds nothing while it would do
/// nothing.
class _LongPressSemantics extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final strings = AppLocalizations.of(context);
    final hint = context.select<CubeViewModel, String?>(
      (viewModel) => viewModel.canOpenSettings
          ? strings.openSettingsAction
          : viewModel.canEdit
          ? strings.editFaceAction
          : null,
    );
    if (hint == null) return child;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      onLongPress: viewModel.longPress,
      onLongPressHint: hint,
      child: child,
    );
  }
}

/// Gives [CubeViewModel] the cube's motion profile: [CubeMotion.reduced]
/// while the device asks for reduced motion
/// ([MediaQuery.disableAnimationsOf]), otherwise [CubeMotion.standard].
class _ForwardMotion extends StatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  State<_ForwardMotion> createState() => _ForwardMotionState();
}

class _ForwardMotionState extends State<_ForwardMotion> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context
        .read<CubeViewModel>()
        .motion = MediaQuery.disableAnimationsOf(context)
        ? CubeMotion.reduced
        : CubeMotion.standard;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tells [CubeViewModel] each time the app's lifecycle state changes, so
/// it can stop ticking in the background and catch up on resume.
class _ForwardLifecycle extends StatefulWidget {
  const new({required this.child});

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
      onStateChange: context.read<CubeViewModel>().appLifecycleChanged,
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
