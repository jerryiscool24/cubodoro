import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/helpers.dart';

/// The daily goal in the cube view model (#22): read from settings, and
/// changed from the settings sheet.
void main() {
  late MockSharedPreferencesAsync prefs;
  late CubeViewModel viewModel;

  CubeViewModel build() {
    final clock = FakeClock(testNow);
    return CubeViewModel(
      facesRepository: FacesRepository(database: deviceDatabase(prefs)),
      haptics: FakeHaptics(),
      clock: clock,
      notifications: FakeNotifications(),
      alerts: FakeAlerts(),
      settingsRepository: SettingsRepository(database: deviceDatabase(prefs)),
      sessionRepository: SessionRepository(
        database: deviceDatabase(prefs),
        clock: clock,
      ),
    );
  }

  setUp(() => prefs = memoryPrefs());
  tearDown(() => viewModel.dispose());

  test('the daily goal is 8 on a fresh install', () async {
    viewModel = build();
    await pumpEventQueue();

    expect(viewModel.today.goal, 8);
  });

  test('the daily goal is the stored one', () async {
    prefs = memoryPrefs({SettingsRepository.dailyGoalKey: 5});
    viewModel = build();
    await pumpEventQueue();

    expect(viewModel.today.goal, 5);
  });

  test('a changed daily goal applies at once and survives a restart', () async {
    viewModel = build();
    await pumpEventQueue();
    var notified = 0;
    viewModel.addListener(() => notified++);

    final saved = viewModel.today.setGoal(12);

    expect(viewModel.today.goal, 12);
    expect(notified, 1);
    await saved;
    viewModel.dispose();
    viewModel = build();
    await pumpEventQueue();
    expect(viewModel.today.goal, 12);
  });

  test('a daily goal outside 1 to 16 is refused and changes nothing', () async {
    viewModel = build();
    await pumpEventQueue();

    expect(() => viewModel.today.setGoal(17), throwsArgumentError);
    expect(viewModel.today.goal, 8);
  });

  test('auto cycle turned off survives a restart', () async {
    viewModel = build();
    await pumpEventQueue();

    await viewModel.setAutoCycle(false);
    viewModel.dispose();
    viewModel = build();
    await pumpEventQueue();

    expect(viewModel.autoCycle, isFalse);
  });
}
