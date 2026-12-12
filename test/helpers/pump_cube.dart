import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// One 60 Hz frame.
const _frame = Duration(microseconds: 16667);

/// Waits for the cube to stop moving.
extension PumpCube on WidgetTester {
  /// Pumps 60 Hz frames until the cube has finished snapping and squashing.
  ///
  /// Use it in place of `pumpAndSettle` once the cube may land on a duration
  /// face: an arming or running face repaints every frame, so the app never
  /// settles. Pass [viewModel] when there is no [CubeView] on screen.
  Future<void> pumpUntilCubeRests([CubeViewModel? viewModel]) async {
    final model =
        viewModel ?? element(find.byType(CubeView)).read<CubeViewModel>();
    await pump();
    for (var i = 0; i < 600 && !model.acceptsInput; i++) {
      await pump(_frame);
    }
    expect(model.acceptsInput, isTrue, reason: 'the cube did not come to rest');
  }
}
