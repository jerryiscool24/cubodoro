import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/domain/cube/flip_direction.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// Opening app settings from the cube (#22): a long-press on the Clock
/// face asks for the settings sheet; on a duration face it does not.
void main() {
  late CubeViewModel viewModel;
  late List<void> requests;

  setUp(() {
    final clock = FakeClock(testNow);
    viewModel = CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(emptyPrefs())),
      haptics: FakeHaptics(),
      clock: clock,
      notifications: FakeNotifications(),
      alerts: FakeAlerts(),
      settingsRepository: SettingsRepository(
        database: deviceDatabase(emptyPrefs()),
      ),
      sessionRepository: SessionRepository(
        database: deviceDatabase(memoryPrefs()),
        clock: clock,
      ),
    );
    requests = [];
    viewModel.settingsRequested.listen(requests.add);
  });

  /// A widget test that disposes the view model at the end of [body].
  void testRequest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        viewModel.dispose();
      }
    });
  }

  testRequest('a long-press on the Clock face asks for settings', (
    tester,
  ) async {
    expect(viewModel.canOpenSettings, isTrue);

    viewModel.longPress();
    await tester.pump();

    expect(requests, hasLength(1));
    expect(viewModel.editing, isNull);
  });

  testRequest('a long-press on a duration face does not ask for settings', (
    tester,
  ) async {
    viewModel.flip(FlipDirection.left);
    await tester.pumpUntilCubeRests(viewModel);
    expect(viewModel.canOpenSettings, isFalse);

    viewModel.longPress();
    await tester.pump();

    expect(requests, isEmpty);
  });

  testRequest('a long-press while the cube moves does not ask for settings', (
    tester,
  ) async {
    viewModel.flip(FlipDirection.left);
    await tester.pump();

    viewModel.longPress();
    await tester.pumpUntilCubeRests(viewModel);

    expect(requests, isEmpty);
  });
}
