import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/painters/tomato_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// A task's estimate as a row of tomatoes, one per Pomodoro: tapping the
/// n-th sets it to n. A screen reader gets one adjustable control instead.
class EstimatePicker extends StatelessWidget {
  /// Shows [estimate] for the task titled [title]; a tap or a screen
  /// reader's adjustment calls [onChanged] with the new estimate.
  const new({
    super.key,
    required this.title,
    required this.estimate,
    required this.onChanged,
  });

  /// The task's title, which a screen reader names the control by.
  final String title;

  /// The task's estimate, [Task.minEstimate] to [Task.maxEstimate].
  final int estimate;

  /// Called with the estimate the user picks.
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final canLower = estimate > Task.minEstimate;
    final canRaise = estimate < Task.maxEstimate;
    return Semantics(
      container: true,
      label: strings.intentionEstimateLabel(title),
      value: strings.intentionPomodoros(estimate),
      increasedValue: canRaise ? strings.intentionPomodoros(estimate + 1) : '',
      decreasedValue: canLower ? strings.intentionPomodoros(estimate - 1) : '',
      onIncrease: canRaise ? () => onChanged(estimate + 1) : null,
      onDecrease: canLower ? () => onChanged(estimate - 1) : null,
      child: ExcludeSemantics(
        child: Wrap(
          children: [
            for (
              var count = Task.minEstimate;
              count <= Task.maxEstimate;
              count++
            )
              _Tomato(
                count: count,
                filled: count <= estimate,
                onTap: () => onChanged(count),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tomato extends StatelessWidget {
  const new({required this.count, required this.filled, required this.onTap});

  final int count;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: AppLocalizations.of(context).intentionPomodoros(count),
      child: InkResponse(
        onTap: onTap,
        child: SizedBox.square(
          dimension: AppTheme.minTapTarget,
          child: CustomPaint(
            painter: TomatoPainter(
              filled: filled,
              color: filled ? AppTheme.accent : AppTheme.textQuiet,
            ),
          ),
        ),
      ),
    );
  }
}
