import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/settings/view_models/daily_quote_setting.dart';
import 'package:cubodoro/ui/settings/widgets/data_section.dart';
import 'package:cubodoro/ui/settings/widgets/focus_lock_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The app settings: the auto cycle toggle and the daily goal, read from
/// and written through [CubeViewModel], so a change applies to the cube at
/// once and is stored; the daily quote toggle, through
/// [DailyQuoteSetting]; Focus lock, where the device can lock; and the
/// data's Export, Import and Delete all data.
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
            const _DailyQuoteTile(),
            const FocusLockSection(),
            const DataSection(),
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

class _DailyQuoteTile extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final setting = context.watch<DailyQuoteSetting>();
    return SwitchListTile(
      title: Text(strings.settingsDailyQuote),
      subtitle: Text(strings.settingsDailyQuoteDetail),
      value: setting.isOn,
      onChanged: setting.setOn,
    );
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
            viewModel.today.fixedGoal,
            viewModel.today.canLowerGoal,
            viewModel.today.canRaiseGoal,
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
            onPressed: canLower
                ? () => viewModel.today.setGoal(goal - 1)
                : null,
            icon: const Icon(Icons.remove),
          ),
          IconButton(
            tooltip: strings.settingsMoreRounds,
            onPressed: canRaise
                ? () => viewModel.today.setGoal(goal + 1)
                : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
