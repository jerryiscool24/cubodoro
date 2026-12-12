import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/system_clock.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The composition root: builds every dependency by constructor and exposes
/// it through provider.
///
/// This is the only place objects are wired together. There are no
/// singletons, service locators or globals.
///
/// [clock] defaults to the system clock and [prefs] to the device's
/// key-value storage; tests pass fakes.
List<SingleChildWidget> buildProviders({
  Clock clock = const SystemClock(),
  SharedPreferencesAsync? prefs,
}) {
  return [
    Provider<Clock>.value(value: clock),
    Provider<FacesRepository>(
      create: (_) => FacesRepository(prefs: prefs ?? SharedPreferencesAsync()),
    ),
    ChangeNotifierProvider<CubeViewModel>(
      create: (context) =>
          CubeViewModel(facesRepository: context.read<FacesRepository>()),
    ),
  ];
}
