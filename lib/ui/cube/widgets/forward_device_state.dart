import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Tells [CubeViewModel] what the device says, for as long as [child]
/// shows:
///
/// - each time the app's lifecycle state changes, so it can stop ticking
///   in the background and catch up on resume;
/// - the cube's motion profile: [CubeMotion.reduced] while the device asks
///   for reduced motion ([MediaQuery.disableAnimationsOf]), otherwise
///   [CubeMotion.standard].
class ForwardDeviceState extends StatefulWidget {
  /// Forwards the device's state while [child] shows.
  const new({required this.child, super.key});

  /// What shows.
  final Widget child;

  @override
  State<ForwardDeviceState> createState() => _ForwardDeviceStateState();
}

class _ForwardDeviceStateState extends State<ForwardDeviceState> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onStateChange: context.read<CubeViewModel>().appLifecycleChanged,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context
        .read<CubeViewModel>()
        .motion = MediaQuery.disableAnimationsOf(context)
        ? CubeMotion.reduced
        : CubeMotion.standard;
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
