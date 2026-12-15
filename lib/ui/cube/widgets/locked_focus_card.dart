import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/app_buttons.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// What the user should know about Focus lock during a focus session, if
/// anything: how to end a locked one that goes on with another face in
/// front, or that the session isn't locked though it should be.
///
/// On the Clock face a bar fills while the cube is held, and Settings,
/// which a long-press no longer opens, stays a tap away so Focus lock can
/// be turned off. The card lets touches through to the cube, all but that
/// button. A screen reader reads it out as it appears (a live region).
class LockedFocusCard extends StatelessWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final (isAway, isNotLocked) = context.select<CubeViewModel, (bool, bool)>(
      (viewModel) =>
          (viewModel.lockedFocus.isAway, viewModel.lockedFocus.isNotLocked),
    );
    if (!isAway && !isNotLocked) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(AppTheme.sheetPadding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTheme.checkInMaxWidth),
        child: isAway ? const _Away() : const _NotLocked(),
      ),
    );
  }
}

/// That the session isn't locked, though it goes on.
class _NotLocked extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return IgnorePointer(
      child: _Message(strings.focusNotLocked, strings.focusNotLockedDetail),
    );
  }
}

/// That the session is still on behind the face in front, or paused by it,
/// and how to end it.
class _Away extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final isOnClock = context.select<CubeViewModel, bool>(
      (viewModel) => viewModel.faceIn(viewModel.activeFace) == null,
    );
    final isPaused = context.select<CubeViewModel, bool>(
      (viewModel) => viewModel.timer is TimerPaused,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IgnorePointer(
          child: _Message(
            isPaused ? strings.focusPausedAway : strings.focusStillOn,
            isOnClock ? strings.focusHoldToEnd : strings.focusFlipToEnd,
          ),
        ),
        if (isOnClock) ...[
          const IgnorePointer(child: _HoldBar()),
          SecondaryButton(
            onPressed: context.read<CubeViewModel>().openSettings,
            child: Text(strings.settingsTitle),
          ),
        ],
      ],
    );
  }
}

/// A [title] over its [detail], read out to a screen reader as it appears.
class _Message extends StatelessWidget {
  const new(this.title, this.detail);

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // Merged outside, so the node that is announced is the one with the text.
    return MergeSemantics(
      child: Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            Text(
              detail,
              style: textTheme.bodyMedium?.copyWith(color: AppTheme.textQuiet),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Fills as the cube is held. Left out for a screen reader, which ends the
/// session with an action instead.
class _HoldBar extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: AppTheme.editorGap),
      child: ValueListenableBuilder<double>(
        valueListenable: context.read<CubeViewModel>().lockedFocus.holdProgress,
        builder: (context, held, _) => LinearProgressIndicator(value: held),
      ),
    ),
  );
}
