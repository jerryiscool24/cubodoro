import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The one screen of the app: the cube.
///
/// Empty for now apart from its localised title. Reads state only from
/// [CubeViewModel].
class CubeView extends StatelessWidget {
  /// Creates the cube screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<CubeViewModel>();
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Text(
            l10n.appTitle,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        ),
      ),
    );
  }
}
