import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Today's intention: the screen where the user plans up to three tasks
/// for the day.
///
/// Start focusing and Skip both call [onDone]; the launch gate then moves
/// on to the cube.
class IntentionView extends StatelessWidget {
  /// Creates the intention screen, which calls [onDone] when the user is
  /// finished with it.
  const new({required this.onDone, super.key});

  /// Called when the user taps Start focusing or Skip.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.intentionTitle),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(onPressed: onDone, child: Text(strings.intentionSkip)),
        ],
      ),
    );
  }
}
