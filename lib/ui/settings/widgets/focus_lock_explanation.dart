import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/announced_text.dart';
import 'package:cubodoro/ui/core/app_buttons.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/settings/view_models/focus_lock_setting.dart';
import 'package:cubodoro/ui/settings/widgets/allow_list_problem_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// What Focus lock does and how to get out of it, on one screen, before any
/// permission is asked.
///
/// Its button asks for the permission and, once given, for the apps to let
/// through where the platform has such a list, then closes the screen with
/// Focus lock on. A refusal is said here and leaves it off.
class FocusLockExplanation extends StatelessWidget {
  /// Creates the explanation.
  const new({super.key});

  /// Opens the explanation over the settings sheet in [context]: it moves
  /// in as the platform's screens do, or appears at once with Reduce Motion
  /// on.
  static Future<void> show(BuildContext context) {
    context.read<CubeViewModel>().lockedFocus.setting.clearRefusal();
    return Navigator.of(context).push(
      MediaQuery.disableAnimationsOf(context)
          ? PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (_, _, _) => const FocusLockExplanation(),
            )
          : MaterialPageRoute<void>(
              builder: (_) => const FocusLockExplanation(),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.focusLock),
        leading: IconButton(
          tooltip: strings.focusLockClose,
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: const SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppTheme.sheetPadding),
          child: _Content(),
        ),
      ),
    );
  }
}

/// The explanation itself, then the button that turns Focus lock on and
/// what went wrong the last time it was tapped, if anything did.
class _Content extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final setting = context.read<CubeViewModel>().lockedFocus.setting;
    const gap = SizedBox(height: AppTheme.sheetPadding);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Points(
          hasAllowList: setting.allowList != null,
          pinsApp: setting.pinsApp,
        ),
        gap,
        Text(
          setting.pinsApp
              ? strings.focusLockExplainPinPrompt
              : strings.focusLockExplainPermission,
        ),
        gap,
        _Refusal(setting),
        if (setting.allowList case final allowList?)
          AllowListProblemText(allowList),
        PrimaryButton(
          onPressed: () => _turnOn(context, setting),
          child: Text(strings.focusLockTurnOn),
        ),
      ],
    );
  }

  Future<void> _turnOn(BuildContext context, FocusLockSetting setting) async {
    final on = await setting.turnOn();
    // The user may have closed this screen while the system asked.
    if (!on || !context.mounted) return;
    if (ModalRoute.isCurrentOf(context) ?? false) Navigator.of(context).pop();
  }
}

/// What Focus lock does, what stays open, when it lifts and the ways out.
class _Points extends StatelessWidget {
  const new({required this.hasAllowList, required this.pinsApp});

  final bool hasAllowList;
  final bool pinsApp;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      children: [
        _Point(Icons.block, strings.focusLockExplainBlock),
        if (hasAllowList)
          _Point(Icons.call_outlined, strings.focusLockExplainAllowed),
        _Point(Icons.lock_open, strings.focusLockExplainLift),
        _Point(Icons.touch_app_outlined, strings.focusLockExplainEnd),
        if (pinsApp) ...[
          _Point(
            Icons.phone_disabled_outlined,
            strings.focusLockExplainPinCalls,
          ),
          _Point(Icons.push_pin_outlined, strings.focusLockExplainPinUnpin),
          _Point(Icons.phonelink_lock, strings.focusLockExplainPinLockScreen),
        ],
        _Point(Icons.toggle_off_outlined, strings.focusLockExplainOff),
      ],
    );
  }
}

/// One point of the explanation, beside its [icon].
class _Point extends StatelessWidget {
  const new(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(text),
  );
}

/// Says that the permission was refused, if it was the last time it was
/// asked, and reads it out to a screen reader.
class _Refusal extends StatelessWidget {
  const new(this.setting);

  final FocusLockSetting setting;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: setting,
    builder: (context, _) => setting.wasRefused
        ? AnnouncedText(AppLocalizations.of(context).focusLockRefused)
        : const SizedBox.shrink(),
  );
}
