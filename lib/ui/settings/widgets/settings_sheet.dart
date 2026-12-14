import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/settings/view_models/backup_view_model.dart';
import 'package:cubodoro/ui/settings/view_models/daily_quote_setting.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The app settings: the auto cycle toggle and the daily goal, read from
/// and written through [CubeViewModel], so a change applies to the cube at
/// once and is stored; the daily quote toggle, through
/// [DailyQuoteSetting]; and the data's Export, Import and Delete all data.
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

/// Export, Import, Delete all data, and the note that the data lives only
/// on this device.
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
        ListTile(
          leading: const Icon(Icons.file_open_outlined),
          title: Text(strings.settingsImport),
          subtitle: Text(strings.settingsImportDetail),
          onTap: () => _import(context),
        ),
        ListTile(
          leading: const Icon(Icons.delete_forever_outlined),
          title: Text(strings.settingsDeleteAll),
          subtitle: Text(strings.settingsDeleteAllDetail),
          onTap: () => _deleteAll(context),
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

  Future<void> _import(BuildContext context) async {
    final strings = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await context.read<BackupViewModel>().import(
      confirm: () => _confirmImport(context),
    );
    final message = switch (outcome) {
      ImportOutcome.cancelled => null,
      ImportOutcome.imported => strings.settingsImportDone,
      ImportOutcome.newerVersion => strings.settingsImportNewer,
      ImportOutcome.olderVersion => strings.settingsImportOlder,
      ImportOutcome.notABackup => strings.settingsImportNotABackup,
      ImportOutcome.failed => strings.settingsImportFailed,
      ImportOutcome.importFailed => strings.settingsImportNotImported,
    };
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// Asks twice, then deletes all the data and closes everything over the
  /// launch gate, which starts again as on a fresh install.
  Future<void> _deleteAll(BuildContext context) async {
    final strings = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final viewModel = context.read<BackupViewModel>();
    final deleted = await viewModel.deleteAll(
      confirm: () async =>
          await _ask(
            context,
            title: strings.deleteAllFirstTitle,
            body: strings.deleteAllFirstBody,
            yes: strings.deleteAllContinue,
          ) &&
          context.mounted &&
          await _ask(
            context,
            title: strings.deleteAllSecondTitle,
            body: strings.deleteAllSecondBody,
            yes: strings.deleteAllConfirm,
          ),
    );
    switch (deleted) {
      case DeleteOutcome.cancelled:
        return;
      case DeleteOutcome.deleted:
        navigator.popUntil((route) => route.isFirst);
      case DeleteOutcome.failed:
        messenger.showSnackBar(
          SnackBar(content: Text(strings.settingsDeleteAllFailed)),
        );
    }
  }

  /// Asks [title] with [body]; completes with whether the user chose [yes]
  /// over Cancel.
  static Future<bool> _ask(
    BuildContext context, {
    required String title,
    required String body,
    required String yes,
  }) async {
    if (!context.mounted) return false;
    final strings = AppLocalizations.of(context);
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.deleteAllCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  /// Asks whether to replace all the data with the picked backup.
  static Future<bool> _confirmImport(BuildContext context) async {
    if (!context.mounted) return false;
    final strings = AppLocalizations.of(context);
    final replace = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.importConfirmTitle),
        content: Text(strings.importConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.importConfirmCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.importConfirmReplace),
          ),
        ],
      ),
    );
    return replace ?? false;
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
