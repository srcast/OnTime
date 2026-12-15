import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:on_time/database/migrations/session_id_migration.dart';
import 'package:on_time/database/tables/configs.dart';
import 'package:on_time/database/tables/hour_value_rules.dart';
import 'package:on_time/database/tables/points.dart';
import 'package:on_time/database/tables/sessions.dart';
import 'package:on_time/database/tables/work.dart';
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

// flutter clean
// flutter pub run build_runner build

@DriftDatabase(tables: [Points, Sessions, Configurations, HourValueRules, Work])
class AppDatabase extends _$AppDatabase {
  // After generating code, this class needs to define a `schemaVersion` getter
  // and a constructor telling drift where the database should be stored.
  AppDatabase({QueryExecutor? executor}) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 4;

  // newest changes run first: the older migrations use the current tables (names and columns)
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade:
        (m, from, to) => transaction(() async {
          // v4: tables and columns in english
          if (from < 4) {
            await m.renameTable(points, 'pontos');
            await m.renameTable(hourValueRules, 'hour_value_politics');
            await m.renameColumn(
              hourValueRules,
              'day_off_week',
              hourValueRules.dayOfWeek,
            );
            await m.renameTable(sessions, 'session');
          }
          // v3: chosen currency
          if (from < 3) {
            await m.addColumn(configurations, configurations.currencyCode);
          }
          // v2: session id yyyyMMdd
          if (from < 2) {
            await SessionIdMigration.run(this);
          }
        }),
  );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationSupportDirectory();
    final dbFolder = Directory('${dir.path}/database');
    if (!await dbFolder.exists()) {
      await dbFolder.create(recursive: true);
    }

    final file = File('${dbFolder.path}/ontimedb.sqlite');
    return NativeDatabase(file);
  });
}
