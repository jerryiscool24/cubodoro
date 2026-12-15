import 'dart:async';

import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/settings/view_models/allow_list_setting.dart';
import 'package:cubodoro/ui/settings/widgets/allow_list_problem_text.dart';
import 'package:material_ui/material_ui.dart';

/// The settings row with how many apps Focus lock lets through, which opens
/// the system's app picker to change them.
///
/// It asks for Phone and Messages by name: the system doesn't let the app
/// allow them itself, or tell whether the user did.
class AllowedAppsTile extends StatelessWidget {
  /// Creates the row for [allowList].
  const new(this.allowList, {super.key});

  /// The allow list the row shows and changes.
  final AllowListSetting allowList;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListenableBuilder(
          listenable: allowList,
          builder: (context, _) => ListTile(
            title: Text(strings.allowedApps),
            subtitle: Text(
              strings.allowedAppsDetail(allowList.apps?.count ?? 0),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => unawaited(allowList.pick()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.sheetPadding,
          ),
          child: AllowListProblemText(allowList),
        ),
      ],
    );
  }
}
