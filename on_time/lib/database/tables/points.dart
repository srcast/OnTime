import 'package:drift/drift.dart';

// clock in / clock out records
@DataClassName('Point')
class Points extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  TextColumn get sessionId => text()();
  BoolColumn get getIn => boolean()();
}
