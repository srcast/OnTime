import 'package:on_time/database/database.dart';

// turns a database created with the current schema into the schema of an older version
// (data inserted before is kept) -> reopening it runs the migrations as on a real update
Future<void> toLegacySchema(AppDatabase db, {required int version}) async {
  if (version < 4) {
    // tables and columns had portuguese / wrong names
    await db.customStatement('ALTER TABLE points RENAME TO pontos');
    await db.customStatement(
      'ALTER TABLE hour_value_rules RENAME TO hour_value_politics',
    );
    await db.customStatement(
      'ALTER TABLE hour_value_politics RENAME COLUMN day_of_week TO day_off_week',
    );
    await db.customStatement('ALTER TABLE sessions RENAME TO session');
  }
  if (version < 3) {
    // no chosen currency
    await db.customStatement(
      'ALTER TABLE configurations DROP COLUMN currency_code',
    );
  }

  await db.customStatement('PRAGMA user_version = $version');
}
