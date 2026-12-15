import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Makes the cube in [child] one screen-reader node: it reads out the
/// front face ("25 minute focus, 24 minutes 13 seconds left") and offers
/// every gesture as an action that calls the same [CubeViewModel] command.
///
/// - Flip up, down, left and right: [CubeViewModel.flip], as a swipe.
/// - Pause or resume while a session runs or is paused:
///   [CubeViewModel.togglePause], as a tap.
/// - Open settings on the Clock face, or edit a duration face, when a
///   long-press would: [CubeViewModel.longPress].
/// - End a locked focus session on the Clock face, in place of the 3-second
///   hold: `LockedFocus.endFocus`.
///
/// The faces' own text is left out, so the faces turning past mid-flip
/// are not read.
class CubeSemantics extends StatelessWidget {
  /// Speaks for the cube in [child].
  const new({required this.child, super.key});

  /// The cube.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final strings = AppLocalizations.of(context);
    // Only what is spoken or offered: not every frame of a turn.
    final spoken = context.select<CubeViewModel, _Spoken>(_spoken);
    final pauseLabel = _pauseLabel(strings, spoken.timer);
    final longPressLabel = _longPressLabel(strings, spoken);
    final actions = _actions(
      viewModel,
      strings,
      pauseLabel,
      longPressLabel,
      canEnd: spoken.canEnd,
    );
    return ValueListenableBuilder<Duration>(
      valueListenable: viewModel.remaining,
      builder: (context, remaining, child) => Semantics(
        container: true,
        label: switch (spoken.face) {
          null => _clockLabel(strings, spoken.rounds, spoken.goal),
          final face => _faceLabel(strings, face, spoken.timer, remaining),
        },
        onTap: pauseLabel == null ? null : viewModel.togglePause,
        onTapHint: pauseLabel,
        onLongPress: longPressLabel == null ? null : viewModel.longPress,
        onLongPressHint: longPressLabel,
        customSemanticsActions: actions,
        child: child,
      ),
      child: ExcludeSemantics(child: child),
    );
  }

  /// What the cube speaks and offers, as [viewModel] has it.
  static _Spoken _spoken(CubeViewModel viewModel) => (
    face: viewModel.faceIn(viewModel.activeFace),
    timer: viewModel.timer.face?.slot == viewModel.activeFace
        ? viewModel.timer
        : null,
    isClockAtRest: viewModel.isClockAtRest,
    canEdit: viewModel.canEdit,
    canEnd: viewModel.lockedFocus.canEnd,
    rounds: viewModel.today.roundsToday,
    goal: viewModel.today.goal,
  );

  /// What a tap does to the session [timer] has, or null for nothing.
  static String? _pauseLabel(AppLocalizations strings, TimerState? timer) =>
      switch (timer) {
        TimerRunning() => strings.timerPauseAction,
        TimerPaused() => strings.timerResumeAction,
        _ => null,
      };

  /// What a long-press does, or null for nothing.
  static String? _longPressLabel(AppLocalizations strings, _Spoken spoken) {
    if (spoken.isClockAtRest) return strings.openSettingsAction;
    return spoken.canEdit ? strings.editFaceAction : null;
  }

  /// The four flips, then pause or resume as [pauseLabel], the long-press
  /// as [longPressLabel] and ending a locked session, if each is offered.
  static Map<CustomSemanticsAction, VoidCallback> _actions(
    CubeViewModel viewModel,
    AppLocalizations strings,
    String? pauseLabel,
    String? longPressLabel, {
    required bool canEnd,
  }) => {
    for (final (direction, label) in [
      (FlipDirection.up, strings.flipUpAction),
      (FlipDirection.down, strings.flipDownAction),
      (FlipDirection.left, strings.flipLeftAction),
      (FlipDirection.right, strings.flipRightAction),
    ])
      CustomSemanticsAction(label: label): () => viewModel.flip(direction),
    if (pauseLabel != null)
      CustomSemanticsAction(label: pauseLabel): viewModel.togglePause,
    if (longPressLabel != null)
      CustomSemanticsAction(label: longPressLabel): viewModel.longPress,
    if (canEnd)
      CustomSemanticsAction(label: strings.endFocusAction):
          viewModel.lockedFocus.endFocus,
  };

  /// The Clock face: its name and today's [rounds] against the [goal].
  static String _clockLabel(AppLocalizations strings, int rounds, int goal) =>
      strings.faceSemanticsParts(
        strings.clockFace,
        strings.clockDailyRounds(rounds, goal),
      );

  /// A duration [face]: its label if it says more than its length, its
  /// kind and length, then what [timer] is doing on it with [remaining].
  static String _faceLabel(
    AppLocalizations strings,
    Face face,
    TimerState? timer,
    Duration remaining,
  ) {
    final length = switch (face.kind) {
      FaceKind.focus => strings.faceFocusLength(face.minutes),
      FaceKind.breakTime => strings.faceBreakLength(face.minutes),
    };
    final parts = [
      if (face.label.trim() != '${face.minutes}') face.label,
      length,
      ...switch (timer) {
        null || TimerIdle() => const <String>[],
        TimerArming() => [strings.timerStarting],
        TimerRunning() => [_timeLeft(strings, remaining)],
        TimerPaused() => [strings.timerPaused, _timeLeft(strings, remaining)],
        TimerFinished() => [strings.timerFinished],
      },
    ];
    return parts.reduce(strings.faceSemanticsParts);
  }

  /// [remaining] in whole minutes and seconds, as the digits show it.
  static String _timeLeft(AppLocalizations strings, Duration remaining) {
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds.remainder(60);
    if (minutes == 0) return strings.timeLeftSeconds(seconds);
    if (seconds == 0) return strings.timeLeftMinutes(minutes);
    return strings.timeLeftMinutesSeconds(minutes, seconds);
  }
}

/// What [CubeSemantics] speaks and offers: the front face (null for the
/// Clock face), the timer if it times that face, whether a long-press
/// would open settings and whether it would open the editor, whether a
/// locked session can be ended, then today's rounds and goal.
typedef _Spoken = ({
  Face? face,
  TimerState? timer,
  bool isClockAtRest,
  bool canEdit,
  bool canEnd,
  int rounds,
  int goal,
});
