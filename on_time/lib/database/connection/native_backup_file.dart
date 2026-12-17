import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

// temporary database file with [content] (null -> empty). [use] must close
// what it opens. Returns the file as [use] left it
Future<Uint8List> useDatabaseFile(
  Uint8List? content,
  Future<void> Function(QueryExecutor executor) use,
) async {
  final dir = await Directory.systemTemp.createTemp('ontime_backup');
  try {
    final file = File('${dir.path}/backup.sqlite');
    if (content != null) await file.writeAsBytes(content);

    await use(NativeDatabase(file));

    return await file.readAsBytes();
  } finally {
    await dir.delete(recursive: true);
  }
}
