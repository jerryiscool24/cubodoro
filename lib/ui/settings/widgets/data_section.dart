import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/app_buttons.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/settings/view_models/backup_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The settings sheet's Data section, through [BackupViewModel]: Export,
/// Import, Delete all data, and the note that the data lives only on this
/// device.
class DataSection extends StatelessWidget {
  /// Creates the Data section.
  const new({super.key});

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
  /// over [no], or over Cancel if [no] is not given.
  static Future<bool> _ask(
    BuildContext context, {
    required String title,
    required String body,
    required String yes,
    String? no,
  }) async {
    if (!context.mounted) return false;
    final cancel = no ?? AppLocalizations.of(context).deleteAllCancel;
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancel),
          ),
          DestructiveButton(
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
    return await _ask(
      context,
      title: strings.importConfirmTitle,
      body: strings.importConfirmBody,
      yes: strings.importConfirmReplace,
      no: strings.importConfirmCancel,
    );
  }
}
