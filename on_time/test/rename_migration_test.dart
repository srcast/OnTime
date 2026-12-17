import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/legacy_schema.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/utils/labels.dart';

void main() {
  test(
    'Migracao v3 -> v4 renomeia tabelas e colunas sem perder dados',
    () async {
      final dir = await Directory.systemTemp.createTemp('ontime_migration_v4');
      final file = File('${dir.path}/db.sqlite');

      // v3 data
      var db = AppDatabase(executor: NativeDatabase(file));
      await db
          .into(db.points)
          .insert(
            PointsCompanion.insert(
              date: DateTime(2026, 11, 2, 9),
              sessionId: '20261102',
              getIn: true,
            ),
          );
      await db
          .into(db.hourValueRules)
          .insert(
            HourValueRulesCompanion.insert(
              ruleDescription: HourValueRuleLabels.dayWeekRule,
              hourValue: const Value(30),
              dayOfWeek: const Value('sunday'),
            ),
          );
      await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              sessionId: '20261102',
              day: DateTime(2026, 11, 2),
              minutesWorked: 120,
              profit: const Value(20),
            ),
          );
      await toLegacySchema(db, version: 3);
      await db.close();

      // reopen -> upgrade runs
      db = AppDatabase(executor: NativeDatabase(file));
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });

      final points = await db.select(db.points).get();
      expect(points.single.sessionId, '20261102');

      final rule = await db.select(db.hourValueRules).getSingle();
      expect(rule.dayOfWeek, 'sunday');
      expect(rule.hourValue, 30);

      final session = await db.select(db.sessions).getSingle();
      expect(session.minutesWorked, 120);
      expect(session.profit, 20);

      // only the new names exist
      final tables =
          (await db
                  .customSelect(
                    "SELECT name FROM sqlite_master WHERE type = 'table'",
                  )
                  .get())
              .map((r) => r.read<String>('name'))
              .toSet();
      expect(tables, containsAll(['points', 'hour_value_rules', 'sessions']));
      expect(
        tables.intersection({'pontos', 'hour_value_politics', 'session'}),
        isEmpty,
      );
    },
  );

  // seen in a real database: tables already renamed, user_version back to 3
  // (an older build of the app opened it)
  test('Nomes ja novos mas marcada como v3: abre sem perder dados', () async {
    final dir = await Directory.systemTemp.createTemp('ontime_migration_v3');
    final file = File('${dir.path}/db.sqlite');

    var db = AppDatabase(executor: NativeDatabase(file));
    await db
        .into(db.points)
        .insert(
          PointsCompanion.insert(
            date: DateTime(2026, 11, 2, 9),
            sessionId: '20261102',
            getIn: true,
          ),
        );
    await db.customStatement('PRAGMA user_version = 3');
    await db.close();

    db = AppDatabase(executor: NativeDatabase(file));
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    expect((await db.select(db.points).getSingle()).sessionId, '20261102');
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 4);
  });
}
