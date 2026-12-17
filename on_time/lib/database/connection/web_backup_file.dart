import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

// same as the native one, but the file only exists in memory
Future<Uint8List> useDatabaseFile(
  Uint8List? content,
  Future<void> Function(QueryExecutor executor) use,
) async {
  const path = '/backup.sqlite';
  final sqlite = await WasmSqlite3.loadFromUrl(Uri.parse('sqlite3.wasm'));
  final files = InMemoryFileSystem();
  sqlite.registerVirtualFileSystem(files, makeDefault: true);

  VirtualFileSystemFile open() =>
      files
          .xOpen(
            Sqlite3Filename(path),
            SqlFlag.SQLITE_OPEN_CREATE | SqlFlag.SQLITE_OPEN_READWRITE,
          )
          .file;

  if (content != null) open().xWrite(content, 0);

  await use(WasmDatabase(sqlite3: sqlite, path: path));

  final file = open();
  final bytes = Uint8List(file.xFileSize());
  file.xRead(bytes, 0);

  return bytes;
}
