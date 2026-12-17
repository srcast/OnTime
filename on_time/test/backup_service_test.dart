import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/services/backup_service.dart';
import 'package:on_time/services/configs_service.dart';
import 'package:on_time/services/points_service.dart';
import 'package:on_time/utils/labels.dart';

import 'helpers/legacy_schema.dart';

void main() {
  late AppDatabase db;
  late AppDatabase other; // the device that imports
  late BackupService backup;
  late Directory dir;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    other = AppDatabase(executor: NativeDatabase.memory());
    backup = BackupService(db);
    dir = await Directory.systemTemp.createTemp('ontime_backup_test');

    final configs = ConfigsService(db);
    await configs.ensureConfigExists();
    await configs.updateHourValueBase(12.5);
    await configs.setCurrency('CHF');
    await configs.insertRule(
      HourValueRulesCompanion.insert(
        ruleDescription: HourValueRuleLabels.valueAfterXScheduleRule,
        hourValue: const Value(20),
        afterSchedule: Value(DateTime(0, 1, 1, 23)),
        workStartAt: Value(DateTime(0, 1, 1, 18)),
      ),
    );
    final points = PointsService(db);
    await points.insertPoint(DateTime(2026, 11, 3, 22));
    await points.insertPoint(DateTime(2026, 11, 4, 2));

    await ConfigsService(other).ensureConfigExists();
    await PointsService(other).insertPoint(DateTime(2026, 1, 1, 9));
  });

  tearDown(() async {
    await db.close();
    await other.close();
    await dir.delete(recursive: true);
  });

  Future<List<List<Object>>> content(AppDatabase database) async => [
    await database.select(database.points).get(),
    await database.select(database.sessions).get(),
    await database.select(database.configurations).get(),
    await database.select(database.hourValueRules).get(),
    await database.select(database.work).get(),
  ];

  // bytes of a database file after [change]
  Future<Uint8List> fileWith(
    Future<void> Function(AppDatabase file) change,
  ) async {
    final file = File('${dir.path}/file.sqlite');
    await file.writeAsBytes(await backup.export());
    final database = AppDatabase(executor: NativeDatabase(file));
    await change(database);
    await database.close();
    return file.readAsBytes();
  }

  test('Importar substitui tudo pelo que esta no ficheiro', () async {
    final target = BackupService(other);
    final data = await target.read(await backup.export());
    expect(data.points.length, 2);

    await target.restore(data);

    expect(await content(other), await content(db));
    // the app keeps working on the imported data
    await PointsService(other).insertPoint(DateTime(2026, 11, 10, 9));
    expect((await other.select(other.points).get()).length, 3);
  });

  test('Uma copia de uma versao antiga e migrada', () async {
    final old = await fileWith((file) => toLegacySchema(file, version: 3));

    final data = await backup.read(old);

    expect(data.points.length, 2);
    expect(data.hourValueRules.single.hourValue, 20);
    expect(data.sessions.single.minutesWorked, 240);
  });

  test('Ficheiros invalidos sao recusados', () async {
    final valid = await backup.export();
    final files = {
      'empty': Uint8List(0),
      'text': Uint8List.fromList('not a database'.padRight(200).codeUnits),
      'truncated': Uint8List.sublistView(valid, 0, 600),
      'newer version': await fileWith(
        (file) => file.customStatement('PRAGMA user_version = 99'),
      ),
      'other database': await fileWith(
        (file) => file.customStatement('DROP TABLE points'),
      ),
      'no configuration': await fileWith(
        (file) => file.delete(file.configurations).go(),
      ),
    };

    for (final MapEntry(:key, :value) in files.entries) {
      await expectLater(
        backup.read(value),
        throwsA(isA<BackupException>()),
        reason: key,
      );
    }
  });

  test('Se a importacao falhar ficam os dados que la estavam', () async {
    final valid = await backup.read(await backup.export());
    // two points with the same id -> fails in the middle of the import
    final data = BackupData(
      points: [valid.points.first, valid.points.first],
      sessions: valid.sessions,
      configurations: valid.configurations,
      hourValueRules: valid.hourValueRules,
      work: valid.work,
    );
    final before = await content(other);

    await expectLater(BackupService(other).restore(data), throwsA(anything));

    expect(await content(other), before);
  });
}
