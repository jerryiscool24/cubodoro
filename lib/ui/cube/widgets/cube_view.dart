import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/check_in/widgets/check_in_card.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/clock_button.dart';
import 'package:cubodoro/ui/cube/widgets/cube_gestures.dart';
import 'package:cubodoro/ui/cube/widgets/cube_semantics.dart';
import 'package:cubodoro/ui/cube/widgets/cube_stack.dart';
import 'package:cubodoro/ui/cube/widgets/forward_device_state.dart';
import 'package:cubodoro/ui/cube/widgets/locked_focus_card.dart';
import 'package:cubodoro/ui/cube/widgets/show_on_request.dart';
import 'package:cubodoro/ui/face_editor/widgets/face_editor_flip.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:cubodoro/ui/recap/widgets/recap_view.dart';
import 'package:cubodoro/ui/settings/widgets/settings_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The one screen of the app: the cube, sized to the screen.
///
/// Forwards swipes and taps to [CubeViewModel] and draws what it exposes.
/// A tap pauses or resumes the running face. On the Clock face a Plan
/// button reopens Today's intention and a Recap button opens the day
/// recap. A [CheckInCard] shows at the bottom while a check-in waits for
/// an answer; once it marks the plan's last task done, the day recap
/// opens on its own. A [LockedFocusCard] shows there while a locked focus
/// session goes on behind another face, or a focus session runs without
/// the lock it should have. [CubeSemantics] offers the same
/// commands to a screen reader.
class CubeView extends StatelessWidget {
  /// Creates the cube screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => ForwardDeviceState(
    child: ShowOnRequest(
      requests: (context) => context.read<CubeViewModel>().settingsRequested,
      show: SettingsSheet.show,
      child: ShowOnRequest(
        requests: (context) => context.read<CubeViewModel>().recapRequested,
        show: RecapView.show,
        child: const Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                _SizedCube(),
                Align(alignment: Alignment.topLeft, child: _RecapButton()),
                Align(alignment: Alignment.topRight, child: _PlanButton()),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: LockedFocusCard(),
                ),
                Align(alignment: Alignment.bottomCenter, child: CheckInCard()),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The cube, its gestures and its face editor, sized to the space it has.
class _SizedCube extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size =
          constraints.biggest.shortestSide * AppTheme.cubeScreenFraction;
      return FaceEditorFlip(
        size: size,
        cube: CubeGestures(
          size: size,
          child: Center(
            child: CubeSemantics(child: CubeStack(size: size)),
          ),
        ),
      );
    },
  );
}

/// The Plan button: reopens Today's intention with today's tasks, then
/// returns to the cube.
class _PlanButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return ClockButton(
      label: strings.planButtonLabel,
      text: strings.planButton,
      onPressed: (context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (route) =>
              IntentionView(onDone: () => Navigator.of(route).pop()),
        ),
      ),
    );
  }
}

/// The Recap button: opens the day recap over the cube.
class _RecapButton extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return ClockButton(
      label: strings.recapButtonLabel,
      text: strings.recapButton,
      onPressed: RecapView.show,
    );
  }
}
