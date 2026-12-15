import 'package:drift/drift.dart';

// special hour value rules -> lib/models/hour_value_rule.dart reads them by type
@DataClassName('HourValueRuleRow')
class HourValueRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get ruleDescription => text()();
  RealColumn get hourValue => real().nullable()();
  TextColumn get dayOfWeek => text().nullable()();
  IntColumn get afterMinutesWorked => integer().nullable()();
  DateTimeColumn get afterSchedule => dateTime().nullable()();
  DateTimeColumn get workStartAt =>
      dateTime().nullable()(); // in use with afterSchedule
}
