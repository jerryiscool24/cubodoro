import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/system_clock.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// The composition root: builds every dependency by constructor and exposes
/// it through provider.
///
/// This is the only place objects are wired together. There are no
/// singletons, service locators or globals.
///
/// [clock] defaults to the system clock; tests pass a fake one.
List<SingleChildWidget> buildProviders({Clock clock = const SystemClock()}) {
  return [
    Provider<Clock>.value(value: clock),
    ChangeNotifierProvider<CubeViewModel>(create: (_) => CubeViewModel()),
  ];
}
