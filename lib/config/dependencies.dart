import 'dart:async';

import 'package:cubodoro/config/platform_focus_lock.dart';
import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/backup_repository.dart';
import 'package:cubodoro/data/repositories/data_wipe_repository.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/quote_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/repositories/settings_repository.dart';
import 'package:cubodoro/data/repositories/shown_today_repository.dart';
import 'package:cubodoro/data/repositories/task_repository.dart';
import 'package:cubodoro/data/services/alerts.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/file_share_service.dart';
import 'package:cubodoro/data/services/focus_lock_service.dart';
import 'package:cubodoro/data/services/haptics.dart';
import 'package:cubodoro/data/services/notifications.dart';
import 'package:cubodoro/data/services/system_alerts.dart';
import 'package:cubodoro/data/services/system_clock.dart';
import 'package:cubodoro/data/services/system_file_share_service.dart';
import 'package:cubodoro/data/services/system_haptics.dart';
import 'package:cubodoro/data/services/system_notifications.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/face_editor/view_models/face_editor_view_model.dart';
import 'package:cubodoro/ui/intention/view_models/intention_view_model.dart';
import 'package:cubodoro/ui/launch/view_models/launch_gate_view_model.dart';
import 'package:cubodoro/ui/quote/view_models/quote_view_model.dart';
import 'package:cubodoro/ui/recap/view_models/recap_view_model.dart';
import 'package:cubodoro/ui/settings/view_models/backup_view_model.dart';
import 'package:cubodoro/ui/settings/view_models/daily_quote_setting.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The composition root: builds every dependency by constructor and exposes
/// it through provider.
///
/// This is the only place objects are wired together. There are no
/// singletons, service locators or globals.
///
/// [clock] defaults to the system clock, [haptics] to the device's haptic
/// feedback, [prefs] to the device's key-value storage, [notifications] to
/// the device's local notifications, [alerts] to its speaker and
/// vibration, [fileShare] to its share sheet and [focusLock] to the
/// platform's lock ([platformFocusLock]); tests pass fakes.
/// [database] defaults to the database file on
/// the device, which migrates the Phase 1 values in the preferences on its
/// first use; tests pass an in-memory one. The database is closed with the
/// app.
List<SingleChildWidget> buildProviders({
  Clock clock = const SystemClock(),
  Haptics haptics = const SystemHaptics(),
  SharedPreferencesAsync? prefs,
  DatabaseService? database,
  Notifications? notifications,
  Alerts? alerts,
  FileShareService? fileShare,
  FocusLockService? focusLock,
}) {
  return [
    Provider<Clock>.value(value: clock),
    Provider<Haptics>.value(value: haptics),
    Provider<SharedPreferencesAsync>(
      create: (_) => prefs ?? SharedPreferencesAsync(),
    ),
    Provider<DatabaseService>(
      create: (context) =>
          database ??
          DatabaseService.onDevice(
            phase1Prefs: context.read<SharedPreferencesAsync>(),
          ),
      dispose: (_, database) => database.close(),
    ),
    Provider<Notifications>(
      create: (context) =>
          notifications ??
          SystemNotifications(prefs: context.read<SharedPreferencesAsync>()),
    ),
    Provider<Alerts>(create: (_) => alerts ?? SystemAlerts()),
    Provider<FileShareService>(
      create: (_) => fileShare ?? SystemFileShareService(),
    ),
    Provider<FocusLockService>(create: (_) => focusLock ?? platformFocusLock()),
    Provider<FacesRepository>(
      create: (context) =>
          FacesRepository(database: context.read<DatabaseService>()),
    ),
    Provider<SettingsRepository>(
      create: (context) =>
          SettingsRepository(database: context.read<DatabaseService>()),
    ),
    Provider<SessionRepository>(
      create: (context) => SessionRepository(
        database: context.read<DatabaseService>(),
        clock: context.read<Clock>(),
      ),
    ),
    Provider<PlanRepository>(
      create: (context) =>
          PlanRepository(database: context.read<DatabaseService>()),
    ),
    Provider<TaskRepository>(
      create: (context) => TaskRepository(
        database: context.read<DatabaseService>(),
        clock: context.read<Clock>(),
      ),
      dispose: (_, tasks) => tasks.dispose(),
    ),
    Provider<ShownTodayRepository>(
      create: (context) => ShownTodayRepository(
        prefs: context.read<SharedPreferencesAsync>(),
        clock: context.read<Clock>(),
      ),
    ),
    Provider<BackupRepository>(
      create: (context) => BackupRepository(
        database: context.read<DatabaseService>(),
        clock: context.read<Clock>(),
      ),
      dispose: (_, backups) => backups.dispose(),
    ),
    Provider<DataWipeRepository>(
      create: (context) => DataWipeRepository(
        database: context.read<DatabaseService>(),
        prefs: context.read<SharedPreferencesAsync>(),
      ),
      dispose: (_, wipes) => wipes.dispose(),
    ),
    Provider<BackupViewModel>(
      create: (context) => BackupViewModel(
        backupRepository: context.read<BackupRepository>(),
        dataWipeRepository: context.read<DataWipeRepository>(),
        fileShare: context.read<FileShareService>(),
      ),
    ),
    Provider<CreateFaceEditor>(
      create: (context) {
        final faces = context.read<FacesRepository>();
        return (face) =>
            FaceEditorViewModel(face: face, facesRepository: faces);
      },
    ),
    Provider<CreateIntention>(
      create: (context) {
        final plans = context.read<PlanRepository>();
        final tasks = context.read<TaskRepository>();
        final clock = context.read<Clock>();
        return () => IntentionViewModel(
          planRepository: plans,
          taskRepository: tasks,
          clock: clock,
        );
      },
    ),
    Provider<QuoteRepository>(
      create: (context) => QuoteRepository(
        bundle: rootBundle,
        settings: context.read<SettingsRepository>(),
        clock: context.read<Clock>(),
      ),
    ),
    Provider<CreateQuote>(
      create: (context) {
        final quotes = context.read<QuoteRepository>();
        final fileShare = context.read<FileShareService>();
        return () => QuoteViewModel(quotes: quotes, fileShare: fileShare);
      },
    ),
    Provider<CreateRecap>(
      create: (context) {
        final plans = context.read<PlanRepository>();
        final sessions = context.read<SessionRepository>();
        final clock = context.read<Clock>();
        return () => RecapViewModel(
          planRepository: plans,
          sessionRepository: sessions,
          clock: clock,
        );
      },
    ),
    ChangeNotifierProvider<DailyQuoteSetting>(
      create: (context) => DailyQuoteSetting(
        settings: context.read<SettingsRepository>(),
        dataReplaced: _dataReplaced(context),
      ),
    ),
    ChangeNotifierProvider<LaunchGateViewModel>(
      create: (context) => LaunchGateViewModel(
        shownToday: context.read<ShownTodayRepository>(),
        settings: context.read<SettingsRepository>(),
        dataDeleted: context.read<DataWipeRepository>().deleted,
      ),
    ),
    ChangeNotifierProvider<CubeViewModel>(
      create: (context) => CubeViewModel(
        facesRepository: context.read<FacesRepository>(),
        haptics: context.read<Haptics>(),
        clock: context.read<Clock>(),
        notifications: context.read<Notifications>(),
        alerts: context.read<Alerts>(),
        settingsRepository: context.read<SettingsRepository>(),
        sessionRepository: context.read<SessionRepository>(),
        focusLock: context.read<FocusLockService>(),
        planRepository: context.read<PlanRepository>(),
        taskRepository: context.read<TaskRepository>(),
        planChanged: context.read<TaskRepository>().changed,
        dataReplaced: _dataReplaced(context),
      ),
    ),
  ];
}

/// Fires each time all the app's data was replaced: after an import
/// ([BackupRepository.replaced]) or a delete
/// ([DataWipeRepository.deleted]), so whatever shows it loads it again.
Stream<void> _dataReplaced(BuildContext context) {
  final sources = [
    context.read<BackupRepository>().replaced,
    context.read<DataWipeRepository>().deleted,
  ];
  final subscriptions = <StreamSubscription<void>>[];
  late final StreamController<void> replaced;
  replaced = StreamController<void>(
    onListen: () => subscriptions.addAll([
      for (final source in sources) source.listen(replaced.add),
    ]),
    onCancel: () => Future.wait([
      for (final subscription in subscriptions) subscription.cancel(),
    ]),
  );
  return replaced.stream;
}
