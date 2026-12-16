// web worker of the database. After updating drift, compile it again:
// dart compile js -O4 -o web/drift_worker.js web/drift_worker.dart
import 'package:drift/wasm.dart';

void main() => WasmDatabase.workerMainForOpen();
