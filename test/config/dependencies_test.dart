import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/channel_focus_lock.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/ios_focus_lock.dart';
import 'package:cubodoro/data/services/noop_focus_lock.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/data/services/system_alerts.dart';
import 'package:cubodoro/data/services/system_clock.dart';
import 'package:cubodoro/data/services/system_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../helpers/helpers.dart';

void main() {
  testWidgets('the composition root provides the system clock', (tester) async {
    late Clock clock;
    await tester.pumpWidget(
      MultiProvider(
        providers: buildProviders(),
        child: Builder(
          builder: (context) {
            clock = context.read<Clock>();
            return const SizedBox();
          },
        ),
      ),
    );

    expect(clock, isA<SystemClock>());
  });

  testWidgets('the composition root provides the device notifications and '
      'alerts', (tester) async {
    late Notifications notifications;
    late Alerts alerts;
    await tester.pumpWidget(
      MultiProvider(
        providers: buildProviders(prefs: emptyPrefs()),
        child: Builder(
          builder: (context) {
            notifications = context.read<Notifications>();
            alerts = context.read<Alerts>();
            return const SizedBox();
          },
        ),
      ),
    );

    expect(notifications, isA<SystemNotifications>());
    expect(alerts, isA<SystemAlerts>());
  });

  for (final platform in TargetPlatform.values) {
    testWidgets('the composition root provides the Focus lock of '
        '${platform.name}', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      late FocusLockService focusLock;
      await tester.pumpWidget(
        MultiProvider(
          providers: buildProviders(),
          child: Builder(
            builder: (context) {
              focusLock = context.read<FocusLockService>();
              return const SizedBox();
            },
          ),
        ),
      );
      debugDefaultTargetPlatformOverride = null;

      expect(focusLock, switch (platform) {
        TargetPlatform.android => isA<ChannelFocusLock>(),
        TargetPlatform.iOS => isA<IosFocusLock>(),
        _ => isA<NoopFocusLock>(),
      });
      expect(focusLock.pinsApp, platform == TargetPlatform.android);
    });
  }

  testWidgets('the composition root stores settings in the database it is '
      'given, and closes it with the app', (tester) async {
    final database = DatabaseService.inMemory();
    late SettingsRepository settings;
    await tester.pumpWidget(
      MultiProvider(
        providers: buildProviders(prefs: emptyPrefs(), database: database),
        child: Builder(
          builder: (context) {
            settings = context.read<SettingsRepository>();
            return const SizedBox();
          },
        ),
      ),
    );

    await settings.saveDailyGoal(5);
    expect(await SettingsRepository(database: database).loadDailyGoal(), 5);

    await tester.pumpWidget(const SizedBox());
    await expectLater(database.setting('dailyGoal'), throwsStateError);
  });
}
