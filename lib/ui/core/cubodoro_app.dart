import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/launch/widgets/launch_gate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// The root widget: exposes [providers] to the tree and opens, in the app
/// theme, on the launch gate: the day's first screens, then the cube.
class CubodoroApp extends StatelessWidget {
  /// Creates the app with the dependencies built by the composition root.
  const new({required this.providers, super.key});

  /// Providers built by `buildProviders` in `config/dependencies.dart`.
  final List<SingleChildWidget> providers;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: providers,
      child: MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        theme: AppTheme.theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LaunchGate(),
      ),
    );
  }
}
