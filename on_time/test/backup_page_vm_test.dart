import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/generic_helper.dart';
import 'package:on_time/services/backup_files.dart';
import 'package:on_time/services/backup_service.dart';
import 'package:on_time/services/configs_service.dart';
import 'package:on_time/services/points_service.dart';
import 'package:on_time/viewmodel/configurations/backup_page_vm.dart';
import 'package:on_time/viewmodel/configurations/configurations_config_page_vm.dart';
import 'package:on_time/viewmodel/configurations/define_hour_value_config_page_vm.dart';

// the file stays in memory, no dialogs
class _FakeFiles implements BackupFiles {
  Uint8List? file;

  @override
  Future<bool> save(Uint8List bytes) async {
    file = bytes;
    return true;
  }

  @override
  Future<Uint8List?> pick() async => file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // the feedback messages need it
  late AppDatabase db;
  late _FakeFiles files;
  late BackupPageVM vm;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    files = _FakeFiles();
    vm = BackupPageVM(BackupService(db), files);
    await ConfigsService(db).ensureConfigExists();
  });

  tearDown(() async {
    GenericHelper.selectedCurrencyCode = null;
    await db.close();
  });

  test('Exportar, escolher e importar repoe os dados', () async {
    final points = PointsService(db);
    final configs = ConfigsService(db);
    await configs.updateHourValueBase(10);
    await configs.setCurrency('CHF');
    await points.insertPoint(DateTime(2026, 11, 3, 9));
    await vm.exportBackup();

    await points.insertPoint(DateTime(2026, 11, 3, 17));
    await configs.updateHourValueBase(99);
    await configs.setCurrency('USD');
    final hourValue = DefineHourValueConfigPageVM(configs);
    final configurations = ConfigConfigurationsPageVM(configs);
    await hourValue.loaded;

    final data = await vm.pickBackup();
    expect(await vm.restore(data!), isTrue);
    await hourValue.reload();
    await configurations.reload();

    expect((await db.select(db.points).get()).length, 1);
    expect(hourValue.baseHourValue, 10);
    expect(GenericHelper.selectedCurrencyCode, 'CHF');
    expect(vm.isBusy, isFalse);
  });

  test('Desistir ou escolher um ficheiro invalido nao muda nada', () async {
    expect(await vm.pickBackup(), isNull);

    files.file = Uint8List(200);
    expect(await vm.pickBackup(), isNull);
    expect(vm.isBusy, isFalse);
  });
}
