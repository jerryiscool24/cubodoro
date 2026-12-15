import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Shown while a locked focus session goes on with another face in front:
/// says so and how to end it. Nothing otherwise.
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
    final (isAway, isOnClock) = context.select<CubeViewModel, (bool, bool)>(
      (viewModel) => (
        viewModel.lockedFocus.isAway,
        viewModel.faceIn(viewModel.activeFace) == null,
      ),
    );
    if (!isAway) return const SizedBox.shrink();
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppTheme.sheetPadding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTheme.checkInMaxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IgnorePointer(
              child: _Message(
                isOnClock ? strings.focusHoldToEnd : strings.focusFlipToEnd,
              ),
            ),
            if (isOnClock) ...[
              const IgnorePointer(child: _HoldBar()),
              TextButton(
                onPressed: context.read<CubeViewModel>().openSettings,
                child: Text(strings.settingsTitle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// That the session is still on, and [how] to end it.
class _Message extends StatelessWidget {
  const new(this.how);

  final String how;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      liveRegion: true,
      child: MergeSemantics(
        child: Column(
          children: [
            Text(
              AppLocalizations.of(context).focusStillOn,
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            Text(
              how,
              style: textTheme.bodyMedium?.copyWith(color: AppTheme.mutedInk),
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
