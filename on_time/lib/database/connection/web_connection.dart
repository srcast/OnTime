import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

// stored in the browser (OPFS or IndexedDB). Both files are in web/:
// sqlite3.wasm and drift_worker.js (see web/drift_worker.dart)
QueryExecutor openConnection() => driftDatabase(
  name: 'ontimedb',
  web: DriftWebOptions(
    sqlite3Wasm: Uri.parse('sqlite3.wasm'),
    driftWorker: Uri.parse('drift_worker.js'),
  ),
);
