import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

QueryExecutor openConnection() {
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
