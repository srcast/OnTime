import 'package:drift/drift.dart';
import 'package:on_time/database/connection/connection.dart';
import 'package:on_time/database/migrations/session_id_migration.dart';
import 'package:on_time/database/tables/configs.dart';
import 'package:on_time/database/tables/hour_value_rules.dart';
import 'package:on_time/database/tables/points.dart';
import 'package:on_time/database/tables/sessions.dart';
import 'package:on_time/database/tables/work.dart';

part 'database.g.dart';

// flutter clean
// flutter pub run build_runner build

@DriftDatabase(tables: [Points, Sessions, Configurations, HourValueRules, Work])
class AppDatabase extends _$AppDatabase {
  // After generating code, this class needs to define a `schemaVersion` getter
  // and a constructor telling drift where the database should be stored.
  AppDatabase({QueryExecutor? executor}) : super(executor ?? openConnection());

  @override
  int get schemaVersion => 4;

  // newest changes run first: the older migrations use the current tables (names and columns)
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade:
        (m, from, to) => transaction(() async {
          // v4: tables and columns in english
          // only renames what still has the old name: a database can already have the
          // new ones and an older version number (opened by an older build of the app)
          if (from < 4) {
            if (await _exists('pontos')) {
              await m.renameTable(points, 'pontos');
            }
            if (await _exists('hour_value_politics')) {
              await m.renameTable(hourValueRules, 'hour_value_politics');
            }
            if (await _exists('day_off_week', table: 'hour_value_rules')) {
              await m.renameColumn(
                hourValueRules,
                'day_off_week',
                hourValueRules.dayOfWeek,
              );
            }
            if (await _exists('session')) {
              await m.renameTable(sessions, 'session');
            }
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

  // a table, or a column of a table
  Future<bool> _exists(String name, {String? table}) async {
    final rows =
        await customSelect(
          table == null
              ? "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?"
              : "SELECT 1 FROM pragma_table_info('$table') WHERE name = ?",
          variables: [Variable.withString(name)],
        ).get();

    return rows.isNotEmpty;
  }
}
