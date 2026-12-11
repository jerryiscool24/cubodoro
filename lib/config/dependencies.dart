import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// The composition root: builds every dependency by constructor and exposes
/// it through provider.
///
/// This is the only place objects are wired together. There are no
/// singletons, service locators or globals.
List<SingleChildWidget> buildProviders() {
  return [
    ChangeNotifierProvider<CubeViewModel>(create: (_) => CubeViewModel()),
  ];
}
