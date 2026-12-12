import 'package:cubodoro/domain/models/daily_screen.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/intention/widgets/intention_view.dart';
import 'package:cubodoro/ui/launch/view_models/launch_gate_view_model.dart';
import 'package:cubodoro/ui/quote/widgets/quote_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The app's first screen: each daily screen due today, as
/// [LaunchGateViewModel] decides, then the cube.
class LaunchGate extends StatelessWidget {
  /// Creates the launch gate.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<LaunchGateViewModel>();
    if (viewModel.deciding) return const Scaffold();
    return switch (viewModel.screen) {
      DailyScreen.quote => QuoteView(onDone: viewModel.next),
      DailyScreen.intention => IntentionView(onDone: viewModel.next),
      null => const CubeView(),
    };
  }
}
