// Drift columns name themselves in their own checks (`position.isBetween…`).
// ignore_for_file: recursive_getters

import 'package:cubodoro/data/database/migrations.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/session_outcome.dart';
import 'package:drift/drift.dart';

part 'app_database.g.dart';

// The schema. Only `DatabaseService` and the migrations use these classes:
// everything else reaches the data through repositories.
//
// Changing a table means a new schema version: bump
// `AppDatabase.schemaVersion`, run `dart run drift_dev make-migrations`
// and add the step to `migrations.dart` (see CONTRIBUTING.md).

/// The cube's faces, one row per edited face; a slot without a row shows
/// its default.
@DataClassName('FaceRow')
class Faces extends Table {
  /// The row id, referred to by session records.
  IntColumn get id => integer().autoIncrement()();

  /// Which side of the cube: the `FaceSlot` index, 0 (Clock) to 5.
  IntColumn get position =>
      integer().unique().check(position.isBetweenValues(0, 5))();

  /// `clock`, `focus` or `break`.
  TextColumn get kind =>
      text().check(kind.isIn(const ['clock', 'focus', 'break']))();

  /// The session length in minutes.
  IntColumn get minutes => integer()();

  /// The text shown on the face.
  TextColumn get label => text()();

  /// The ring colour as a 32-bit ARGB value.
  IntColumn get ringColor => integer()();
}

/// A day's plan, keyed by its local calendar date. Unused until the Plan the
/// day spec.
@DataClassName('PlanRow')
class Plans extends Table {
  /// The local calendar date, `YYYY-MM-DD`.
  TextColumn get date => text()();

  /// When the plan was made (UTC).
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {date};
}

/// The tasks of a day's plan. Unused until the Plan the day spec.
@DataClassName('TaskRow')
class Tasks extends Table {
  /// The row id.
  IntColumn get id => integer().autoIncrement()();

  /// The plan the task belongs to.
  TextColumn get planDate => text().references(Plans, #date)();

  /// The task's place in the plan, 1 to 3.
  IntColumn get order =>
      integer().named('order').check(order.isBetweenValues(1, 3))();

  /// What the task is.
  TextColumn get title => text()();

  /// The estimated focus rounds, 1 to 4.
  IntColumn get estimate => integer().check(estimate.isBetweenValues(1, 4))();

  /// `open`, `done`, `carried` or `expired`.
  TextColumn get status =>
      text().check(status.isIn(const ['open', 'done', 'carried', 'expired']))();

  /// The date of the plan this task was carried over from, if any.
  TextColumn get carriedFrom => text().nullable()();
}

/// The session log: one session record per focus or break session that
/// ended.
@DataClassName('SessionRecordRow')
class Sessions extends Table {
  /// The row id.
  IntColumn get id => integer().autoIncrement()();

  /// The face the session ran on, as its **slot index** (`FaceSlot.index`,
  /// the same number as `faces.position`, 1 to 5), not a `faces.id`.
  ///
  /// A face has a row only once edited, but every session runs on a slot,
  /// so the column has no foreign key. 0 (the Clock face) never appears.
  IntColumn get faceId => integer()();

  /// `focus` or `break`: the kind the face had when the session ended.
  ///
  /// Kept on the record so that editing a face later never changes which
  /// past sessions were focus rounds.
  TextColumn get kind => text().check(kind.isIn(const ['focus', 'break']))();

  /// The task the session was for, if any.
  IntColumn get taskId => integer().nullable()();

  /// When the session started (UTC).
  DateTimeColumn get startedAt => dateTime()();

  /// When the session ended (UTC).
  DateTimeColumn get endedAt => dateTime()();

  /// The session length the face was set to, in seconds.
  IntColumn get plannedSeconds => integer()();

  /// How the session ended.
  TextColumn get outcome => textEnum<SessionOutcome>()();
}

/// App settings as key-value text.
@DataClassName('SettingRow')
class Settings extends Table {
  /// The setting's name.
  TextColumn get key => text()();

  /// The setting's value, encoded by its repository.
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// How `faces.kind` and `sessions.kind` store each [FaceKind].
const Map<FaceKind, String> faceKindNames = {
  FaceKind.focus: 'focus',
  FaceKind.breakTime: 'break',
};

/// The [FaceKind] stored as [name] ([faceKindNames]); none for `clock` or
/// anything else.
FaceKind? faceKindNamed(String name) => switch (name) {
  'focus' => FaceKind.focus,
  'break' => FaceKind.breakTime,
  _ => null,
};

/// The drift database behind `DatabaseService`.
@DriftDatabase(tables: [Faces, Plans, Tasks, Sessions, Settings])
class AppDatabase extends _$AppDatabase {
  /// Opens the database over the executor [e]: a device file in the app,
  /// memory in tests.
  new(super.e);

  /// The schema version this build writes. Every bump needs an upgrade
  /// step in `migrations.dart` and an upgrade test from each earlier
  /// version (see CONTRIBUTING.md). Kept a literal: `drift_dev
  /// make-migrations` reads it from the source.
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => migrationStrategy(this);

  /// Drops every table and creates it again, empty, at [schemaVersion].
  ///
  /// Run it in a transaction, so a failure changes nothing.
  Future<void> recreateTables() async {
    final migrator = createMigrator();
    // Children first, so no foreign key is left dangling.
    for (final table in allTables.toList().reversed) {
      await migrator.deleteTable(table.actualTableName);
    }
    await migrator.createAll();
  }
}
