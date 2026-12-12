import 'package:cubodoro/data/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

/// Every schema version, from its snapshot in `drift_schemas/app/`.
///
/// A fresh install must create exactly the latest snapshot, and every
/// earlier version must upgrade to it. Each new schema version adds its
/// snapshot (`dart run drift_dev make-migrations`) and so its upgrade tests
/// here.
void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('a fresh install creates the latest schema', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await verifier.migrateAndValidate(db, GeneratedHelper.versions.last);
  });

  // None yet: version 1 is the first schema.
  for (final from in GeneratedHelper.versions.reversed.skip(1)) {
    test('upgrades a version $from database to the latest schema', () async {
      final schema = await verifier.schemaAt(from);
      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);

      await verifier.migrateAndValidate(db, GeneratedHelper.versions.last);
    });
  }
}
