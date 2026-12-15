import 'dart:async';

import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/settings/widgets/allowed_apps_tile.dart';
import 'package:cubodoro/ui/settings/widgets/focus_lock_explanation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The settings sheet's Focus lock section: its toggle and, once on, the
/// apps it lets through where the platform has such a list; or nothing
/// where the device can't lock.
///
/// Turning it on opens the [FocusLockExplanation], which asks for the
/// permission; turning it off takes effect at once.
class FocusLockSection extends StatelessWidget {
  /// Creates the Focus lock section.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final setting = context.read<CubeViewModel>().lockedFocus.setting;
    return ListenableBuilder(
      listenable: setting,
      builder: (context, _) => setting.isSupported
          ? Column(
              children: [
                SwitchListTile(
                  title: Text(strings.focusLock),
                  subtitle: Text(strings.focusLockDetail),
                  value: setting.isOn,
                  onChanged: (on) => unawaited(
                    on ? FocusLockExplanation.show(context) : setting.turnOff(),
                  ),
                ),
                if (setting.allowList case final allowList? when setting.isOn)
                  AllowedAppsTile(allowList),
              ],
            )
          : const SizedBox.shrink(),
    );
  }
}
