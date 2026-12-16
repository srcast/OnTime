import 'package:drift/drift.dart';

class Configurations extends Table {
  IntColumn get id => integer().autoIncrement()();
  RealColumn get hourValueBase => real().nullable()();
  TextColumn get themeMode => text().nullable()();
  TextColumn get language => text().nullable()();
  BoolColumn get hasSeenTutorial =>
      boolean().withDefault(const Constant(false))();
  // not used (ads removed), kept to avoid a migration only for this
  BoolColumn get showAds => boolean().withDefault(const Constant(true))();
  TextColumn get currencyCode =>
      text().nullable()(); // null -> currency of the device country
}
