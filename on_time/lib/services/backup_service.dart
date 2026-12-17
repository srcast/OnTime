import 'dart:typed_data';

import 'package:on_time/database/connection/backup_file.dart';
import 'package:on_time/database/database.dart';

// the content of a backup file, already validated (and migrated)
class BackupData {
  const BackupData({
    required this.points,
    required this.sessions,
    required this.configurations,
    required this.hourValueRules,
    required this.work,
  });

  final List<Point> points;
  final List<Session> sessions;
  final List<Configuration> configurations;
  final List<HourValueRuleRow> hourValueRules;
  final List<WorkData> work;
}

// not a backup of this app, damaged, or made by a newer version
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => 'BackupException: $message';
}

// all the data in one SQLite file -> the same file works on every platform, and
// an old one goes through the same migrations as the app database
class BackupService {
  BackupService(this.db);

  static const fileName = 'ontime_backup.sqlite';

  final AppDatabase db;

  Future<Uint8List> export() async {
    final data = await _readAll(db);

    return useDatabaseFile(null, (executor) async {
      final file = AppDatabase(executor: executor);
      try {
        await BackupService(file).restore(data);
      } finally {
        await file.close();
      }
    });
  }

  // reads and validates the file, changes nothing in the app database
  Future<BackupData> read(Uint8List content) async {
    _checkHeader(content);

    try {
      late BackupData data;
      await useDatabaseFile(content, (executor) async {
        final file = AppDatabase(executor: executor);
        try {
          data = await _readAll(file); // opening runs the migrations
        } finally {
          await file.close();
        }
      });
      // the app has exactly one configuration
      if (data.configurations.length != 1) {
        throw const BackupException('Invalid configuration');
      }

      return data;
    } on BackupException {
      rethrow;
    } catch (e) {
      // damaged file, or a database of something else
      throw BackupException('Invalid file: $e');
    }
  }

  // replaces everything. If something fails the current data stays as it was
  Future<void> restore(BackupData data) {
    return db.transaction(() async {
      for (final table in db.allTables) {
        await db.delete(table).go();
      }

      await db.batch((batch) {
        batch.insertAll(db.points, data.points);
        batch.insertAll(db.sessions, data.sessions);
        batch.insertAll(db.configurations, data.configurations);
        batch.insertAll(db.hourValueRules, data.hourValueRules);
        batch.insertAll(db.work, data.work);
      });
    });
  }

  // checked before opening: opening an empty or a newer database would change it
  void _checkHeader(Uint8List content) {
    const magic = 'SQLite format 3\u0000';
    if (content.length < 100 ||
        String.fromCharCodes(content, 0, magic.length) != magic) {
      throw const BackupException('Not a database file');
    }

    // user_version -> bytes 60 to 63 of the SQLite header
    final version = ByteData.sublistView(content, 60, 64).getUint32(0);
    if (version == 0) throw const BackupException('Not an OnTime backup');
    if (version > db.schemaVersion) {
      throw const BackupException('Made by a newer version of the app');
    }
  }

  // one transaction -> all the tables from the same moment
  static Future<BackupData> _readAll(AppDatabase source) {
    return source.transaction(
      () async => BackupData(
        points: await source.select(source.points).get(),
        sessions: await source.select(source.sessions).get(),
        configurations: await source.select(source.configurations).get(),
        hourValueRules: await source.select(source.hourValueRules).get(),
        work: await source.select(source.work).get(),
      ),
    );
  }
}
