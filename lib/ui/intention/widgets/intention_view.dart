import 'package:cubodoro/domain/models/carry_over.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/painters/tomato_painter.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/intention/view_models/intention_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Today's intention: the screen where the user plans up to three tasks
/// for the day, each with a title and an estimate of 1 to 4 Pomodoros.
///
/// Open tasks from the last seven days are offered under the plan while
/// it has room; tapping one adds it to today.
///
/// Every edit is stored at once through its own [IntentionViewModel]. Skip
/// is always visible; Start focusing shows once a task is planned. Both
/// call [onDone], and whoever opened the screen moves on (the launch gate
/// to the cube).
///
/// Its text scales with the system text size, scrolling when it no longer
/// fits, and every control is at least 44 x 44.
class IntentionView extends StatelessWidget {
  /// Creates the intention screen, which calls [onDone] when the user is
  /// finished with it.
  const new({required this.onDone, super.key});

  /// Called when the user taps Start focusing or Skip.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<IntentionViewModel>(
      create: (context) => context.read<CreateIntention>()(),
      child: _IntentionScreen(onDone: onDone),
    );
  }
}

class _IntentionScreen extends StatelessWidget {
  const new({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final viewModel = context.watch<IntentionViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.intentionTitle),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(onPressed: onDone, child: Text(strings.intentionSkip)),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.sheetPadding),
          children: [
            Text(strings.intentionPrompt, style: textTheme.bodyMedium),
            const SizedBox(height: AppTheme.sheetPadding),
            for (final task in viewModel.tasks)
              _TaskRow(key: ValueKey(task.id), task: task),
            if (viewModel.canAdd) const _NewTaskField(),
            if (viewModel.offers.isNotEmpty) ...[
              const SizedBox(height: AppTheme.sheetPadding),
              Text(
                strings.intentionCarryOverHeading,
                style: textTheme.titleSmall,
              ),
              for (final offer in viewModel.offers)
                _CarryOverTile(key: ValueKey(offer.task.id), offer: offer),
            ],
            if (viewModel.tasks.isNotEmpty) ...[
              const SizedBox(height: AppTheme.sheetPadding),
              FilledButton(
                onPressed: onDone,
                child: Text(strings.intentionStart),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A planned task: its title, editable, a button to remove it and its
/// estimate.
class _TaskRow extends StatefulWidget {
  const new({required this.task, super.key});

  final Task task;

  @override
  State<_TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<_TaskRow> {
  late final _title = TextEditingController(text: widget.task.title);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final viewModel = context.read<IntentionViewModel>();
    final task = widget.task;
    final id = task.id!;
    return KeyedSubtree(
      key: const ValueKey('intention-task'),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppTheme.sheetPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _title,
                    maxLength: Task.maxTitleLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: strings.intentionTaskLabel(task.order),
                    ),
                    onChanged: (title) => viewModel.rename(id, title),
                  ),
                ),
                IconButton(
                  tooltip: strings.intentionRemoveTask(task.title),
                  onPressed: () => viewModel.remove(id),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            _EstimatePicker(
              title: task.title,
              estimate: task.estimate,
              onChanged: (estimate) => viewModel.setEstimate(id, estimate),
            ),
          ],
        ),
      ),
    );
  }
}

/// A task's estimate as a row of tomatoes, one per Pomodoro: tapping the
/// n-th sets it to n. A screen reader gets one adjustable control instead.
class _EstimatePicker extends StatelessWidget {
  const new({
    required this.title,
    required this.estimate,
    required this.onChanged,
  });

  final String title;
  final int estimate;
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
              color: filled ? AppTheme.accent : AppTheme.mutedInk,
            ),
          ),
        ),
      ),
    );
  }
}

/// An open task from an earlier day, with the Pomodoros left of it:
/// tapping it adds it to today.
class _CarryOverTile extends StatelessWidget {
  const new({required this.offer, super.key});

  final CarryOver offer;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Semantics(
      onTapHint: strings.intentionCarryOverHint,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: AppTheme.minTapTarget,
        title: Text(offer.task.title),
        subtitle: Text(strings.intentionPomodoros(offer.estimate)),
        trailing: const Icon(Icons.add),
        onTap: () => context.read<IntentionViewModel>().carryOver(offer),
      ),
    );
  }
}

/// The field where a task is typed to add it, with its Add button.
class _NewTaskField extends StatefulWidget {
  const new();

  @override
  State<_NewTaskField> createState() => _NewTaskFieldState();
}

class _NewTaskFieldState extends State<_NewTaskField> {
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _title.text;
    if (title.trim().isEmpty) return;
    _title.clear();
    await context.read<IntentionViewModel>().add(title);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _title,
            maxLength: Task.maxTitleLength,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: strings.intentionNewTask),
            onSubmitted: (_) => _add(),
          ),
        ),
        IconButton(
          tooltip: strings.intentionAddTask,
          onPressed: _add,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
