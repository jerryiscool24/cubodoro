import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/settings/view_models/backup_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The app settings: the auto cycle toggle and the daily goal, read from
/// and written through [CubeViewModel], so a change applies to the cube at
/// once and is stored.
///
/// Its text scales with the system text size, scrolling when it no longer
/// fits, and every control is at least 44 x 44 (48 x 48 on Android).
class SettingsSheet extends StatelessWidget {
  /// Creates the settings sheet.
  const new({super.key});

  /// Slides the sheet up from the bottom of the screen in [context].
  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const SettingsSheet(),
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppTheme.sheetPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.sheetPadding,
              ),
              child: Text(
                strings.settingsTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const _AutoCycleTile(),
            const _DailyGoalTile(),
            const _DataSection(),
          ],
        ),
      ),
    );
  }
}

class _AutoCycleTile extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final autoCycle = context.select<CubeViewModel, bool>(
      (viewModel) => viewModel.autoCycle,
    );
    return SwitchListTile(
      title: Text(strings.settingsAutoCycle),
      subtitle: Text(strings.settingsAutoCycleDetail),
      value: autoCycle,
      onChanged: context.read<CubeViewModel>().setAutoCycle,
    );
  }
}

/// Export, and the note that the data lives only on this device.
class _DataSection extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.sheetPadding,
            AppTheme.sheetPadding,
            AppTheme.sheetPadding,
            0,
          ),
          child: Text(strings.settingsData, style: textTheme.titleMedium),
        ),
        ListTile(
          leading: const Icon(Icons.ios_share),
          title: Text(strings.settingsExport),
          subtitle: Text(strings.settingsExportDetail),
          onTap: () => _export(context),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.sheetPadding,
          ),
          child: Text(strings.settingsDataOnDevice, style: textTheme.bodySmall),
        ),
      ],
    );
  }

  Future<void> _export(BuildContext context) async {
    final failed = AppLocalizations.of(context).settingsExportFailed;
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final exported = await context.read<BackupViewModel>().export(
      origin: origin,
    );
    if (!exported) messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}

/// The daily goal, with buttons a round fewer and more.
class _DailyGoalTile extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final viewModel = context.read<CubeViewModel>();
    final (goal, canLower, canRaise) = context
        .select<CubeViewModel, (int, bool, bool)>(
          (viewModel) => (
            viewModel.dailyGoal,
            viewModel.canLowerDailyGoal,
            viewModel.canRaiseDailyGoal,
          ),
        );
    return ListTile(
      title: Text(strings.settingsDailyGoal),
      subtitle: Text(strings.settingsDailyGoalRounds(goal)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: strings.settingsFewerRounds,
            onPressed: canLower ? () => viewModel.setDailyGoal(goal - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          IconButton(
            tooltip: strings.settingsMoreRounds,
            onPressed: canRaise ? () => viewModel.setDailyGoal(goal + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
