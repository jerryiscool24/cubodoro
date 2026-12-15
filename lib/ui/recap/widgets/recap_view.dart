import 'package:cubodoro/domain/models/day_recap.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/recap/view_models/recap_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The day recap: tasks done of tasks planned, Pomodoros completed, focus
/// minutes and Focus lock escapes for today, from [RecapViewModel].
///
/// With nothing planned the tasks figure is left out, and with no escapes
/// theirs. A screen reader
/// reads each figure with its label as one item. Close returns to the
/// cube.
class RecapView extends StatelessWidget {
  /// Creates the recap screen.
  const new({super.key});

  /// Opens the recap over the cube: it fades in, or appears at once with
  /// Reduce Motion on.
  static Future<void> show(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : AppTheme.recapEntrance;
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (_, _, _) => const RecapView(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<RecapViewModel>(
      create: (context) => context.read<CreateRecap>()(),
      child: const _RecapScreen(),
    );
  }
}

class _RecapScreen extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final recap = context.select<RecapViewModel, DayRecap?>(
      (viewModel) => viewModel.recap,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.recapTitle),
        leading: IconButton(
          tooltip: strings.recapClose,
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: recap == null
            ? const SizedBox.shrink()
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppTheme.sheetPadding),
                  child: _Figures(recap),
                ),
              ),
      ),
    );
  }
}

/// [recap]'s figures, one under another.
class _Figures extends StatelessWidget {
  const new(this.recap);

  final DayRecap recap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (recap.isPlanned)
          _Figure(
            value: strings.recapTasksFigure(
              recap.tasksDone,
              recap.tasksPlanned,
            ),
            caption: strings.recapTasksCaption,
            semanticsLabel: strings.recapTasksLabel(
              recap.tasksDone,
              recap.tasksPlanned,
            ),
          ),
        _Figure(
          value: '${recap.pomodoros}',
          caption: strings.recapPomodorosCaption(recap.pomodoros),
          semanticsLabel: strings.recapPomodorosLabel(recap.pomodoros),
        ),
        _Figure(
          value: '${recap.focusMinutes}',
          caption: strings.recapMinutesCaption(recap.focusMinutes),
          semanticsLabel: strings.recapMinutesLabel(recap.focusMinutes),
        ),
        if (recap.escapes > 0)
          _Figure(
            value: '${recap.escapes}',
            caption: strings.recapEscapesCaption(recap.escapes),
            semanticsLabel: strings.recapEscapesLabel(recap.escapes),
          ),
      ],
    );
  }
}

/// One figure of the recap: [value] drawn large over its [caption], read
/// by a screen reader as [semanticsLabel].
class _Figure extends StatelessWidget {
  const new({
    required this.value,
    required this.caption,
    required this.semanticsLabel,
  });

  final String value;
  final String caption;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: semanticsLabel,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.sheetPadding),
        child: Column(
          children: [
            Text(
              value,
              style: textTheme.displayMedium?.copyWith(
                fontFamily: AppTheme.headingFont,
                fontWeight: AppTheme.faceFontWeight,
              ),
            ),
            Text(
              caption,
              style: textTheme.bodyLarge?.copyWith(color: AppTheme.textQuiet),
            ),
          ],
        ),
      ),
    );
  }
}
