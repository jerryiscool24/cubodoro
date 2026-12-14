import 'dart:async';

import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/check_in/widgets/check_in_card.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_semantics.dart';
import 'package:cubodoro/ui/cube/widgets/cube_stack.dart';
import 'package:cubodoro/ui/face_editor/widgets/face_editor_flip.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:cubodoro/ui/recap/widgets/recap_view.dart';
import 'package:cubodoro/ui/settings/widgets/settings_sheet.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The one screen of the app: the cube, sized to the screen.
///
/// Forwards swipes and taps to [CubeViewModel] and draws what it exposes.
/// A tap pauses or resumes the running face. On the Clock face a Plan
/// button reopens Today's intention and a Recap button opens the day
/// recap. A [CheckInCard] shows at the bottom while a check-in waits for
/// an answer; once it marks the plan's last task done, the day recap
/// opens on its own. [CubeSemantics] offers the same commands to a screen
/// reader.
class CubeView extends StatelessWidget {
  /// Creates the cube screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => _ForwardLifecycle(
    child: _ForwardMotion(
      child: _ShowSettings(
        child: _ShowRecap(
          child: Scaffold(
            body: SafeArea(
              child: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final size =
                          constraints.biggest.shortestSide *
                          AppTheme.cubeScreenFraction;
                      return FaceEditorFlip(
                        size: size,
                        cube: _CubeGestures(
                          size: size,
                          child: Center(
                            child: CubeSemantics(child: CubeStack(size: size)),
                          ),
                        ),
                      );
                    },
                  ),
                  const Align(
                    alignment: Alignment.topLeft,
                    child: _RecapButton(),
                  ),
                  const Align(
                    alignment: Alignment.topRight,
                    child: _PlanButton(),
                  ),
                  const Align(
                    alignment: Alignment.bottomCenter,
                    child: CheckInCard(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The Plan button: reopens Today's intention with today's tasks, then
/// returns to the cube. Shown only while the Clock face is in front and
/// at rest ([CubeViewModel.canOpenSettings]), so never over a running session.
class _PlanButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final visible = context.select<CubeViewModel, bool>(
      (viewModel) => viewModel.canOpenSettings,
    );
    if (!visible) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    return Semantics(
      label: strings.planButtonLabel,
      button: true,
      excludeSemantics: true,
      child: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (route) =>
                IntentionView(onDone: () => Navigator.of(route).pop()),
          ),
        ),
        child: Text(strings.planButton),
      ),
    );
  }
}

/// The Recap button: opens the day recap over the cube. Shown, like the
/// Plan button, only while the Clock face is in front and at rest.
class _RecapButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final visible = context.select<CubeViewModel, bool>(
      (viewModel) => viewModel.canOpenSettings,
    );
    if (!visible) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    return Semantics(
      label: strings.recapButtonLabel,
      button: true,
      excludeSemantics: true,
      child: TextButton(
        onPressed: () => RecapView.show(context),
        child: Text(strings.recapButton),
      ),
    );
  }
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
      // [CubeSemantics] offers these gestures to a screen reader.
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

/// Opens the [RecapView] each time [CubeViewModel] asks for it
/// ([CubeViewModel.recapRequested]).
class _ShowRecap extends StatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  State<_ShowRecap> createState() => _ShowRecapState();
}

class _ShowRecapState extends State<_ShowRecap> {
  late final StreamSubscription<void> _requests;

  @override
  void initState() {
    super.initState();
    _requests = context.read<CubeViewModel>().recapRequested.listen((_) {
      if (mounted) unawaited(RecapView.show(context));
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
