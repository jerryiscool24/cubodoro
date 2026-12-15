import 'package:cubodoro/domain/models/allow_list.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/settings/view_models/allow_list_setting.dart';
import 'package:material_ui/material_ui.dart';

/// Says why the last pick of allowed apps changed nothing, if it didn't,
/// and reads it out to a screen reader.
class AllowListProblemText extends StatelessWidget {
  /// Creates the text for [allowList].
  const new(this.allowList, {super.key});

  /// The allow list whose problem is shown.
  final AllowListSetting allowList;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: allowList,
      builder: (context, _) {
        final text = switch (allowList.problem) {
          AllowListProblem.tooManyApps => strings.allowedAppsTooMany(
            AllowList.maxApps,
          ),
          AllowListProblem.pickerFailed => strings.allowedAppsFailed,
          null => null,
        };
        if (text == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: AppTheme.sheetPadding),
          child: Semantics(liveRegion: true, child: Text(text)),
        );
      },
    );
  }
}
