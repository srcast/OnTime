import 'package:drift/drift.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/app_feedback.dart';
import 'package:on_time/helpers/generic_helper.dart';
import 'package:on_time/utils/enums.dart';

class ConfigsService {
  final AppDatabase db;

  ConfigsService(this.db);

  Future<Configuration> ensureConfigExists() async {
    var existing = await db.select(db.configurations).get();

    if (existing.isEmpty) {
      await db
          .into(db.configurations)
          .insert(
            ConfigurationsCompanion.insert(
              id: Value(1),
              hourValueBase: Value(0),
              themeMode: Value(
                GenericHelper.getAppThemeAsString(AppThemeMode.light),
              ),
              language: Value(
                GenericHelper.getLanguageOptAsString(LanguageOptions.english),
              ),
            ),
          );
    }

    existing = await db.select(db.configurations).get();

    return existing.first;
  }

  Future<double?> getHourValueBase() async {
    var config =
        await (db.selectOnly(db.configurations)
          ..addColumns([db.configurations.hourValueBase])).getSingleOrNull();

    return config?.read<double>(db.configurations.hourValueBase);
  }

  Future<void> updateHourValueBase(double value) async {
    await (db.update(db.configurations)
      ..where((c) => c.id.equals(1))) // there is only one record
    .write(ConfigurationsCompanion(hourValueBase: Value(value)));
  }

  Future<List<HourValueRuleRow>> getHourValueRules() async {
    return await (db.select(db.hourValueRules)
      ..orderBy([(r) => OrderingTerm(expression: r.id)])).get();
  }

  Future<void> insertRule(HourValueRulesCompanion rule) async {
    await db.into(db.hourValueRules).insert(rule);
  }

  Future<void> deleteRule(HourValueRuleRow ruleToDelete) async {
    await (db.delete(db.hourValueRules)
      ..where((p) => p.id.equals(ruleToDelete.id))).go();
  }

  Future<int> updateRule(HourValueRulesCompanion ruleToUpdate) async {
    return await (db.update(db.hourValueRules)
      ..where((p) => p.id.equals(ruleToUpdate.id.value))).write(ruleToUpdate);
  }

  Future<Configuration?> getConfigs() async {
    return await db.select(db.configurations).getSingleOrNull();
  }

  Future<void> setTheme(AppThemeMode themeMode) async {
    var theme = GenericHelper.getAppThemeAsString(themeMode);
    final config = await db.select(db.configurations).getSingleOrNull();
    if (config != null) {
      await (db.update(db.configurations)..where(
        (c) => c.id.equals(config.id),
      )).write(ConfigurationsCompanion(themeMode: Value(theme)));
    }
  }

  Future<void> setLanguage(LanguageOptions lang) async {
    var language = GenericHelper.getLanguageOptAsString(lang);
    final config = await db.select(db.configurations).getSingleOrNull();
    if (config != null) {
      await (db.update(db.configurations)..where(
        (c) => c.id.equals(config.id),
      )).write(ConfigurationsCompanion(language: Value(language)));
    }
  }

  Future<void> setCurrency(String currencyCode) async {
    await (db.update(db.configurations)..where(
      (c) => c.id.equals(1),
    )).write(ConfigurationsCompanion(currencyCode: Value(currencyCode)));
  }

  Future<bool> hasSeenTutorial() async {
    try {
      final config = await db.select(db.configurations).getSingleOrNull();

      return config != null ? config.hasSeenTutorial : false;
    } catch (e, s) {
      AppFeedback.logError('ConfigsService.hasSeenTutorial', e, s);
      return true;
    }
  }

  Future<void> updateHasSeenTutorial(bool hasSeenTutorial) async {
    await (db.update(db.configurations)..where(
      (c) => c.id.equals(1),
    )).write(ConfigurationsCompanion(hasSeenTutorial: Value(hasSeenTutorial)));
  }

  Future<void> updateShowAds(bool showInterstitialAds) async {
    await (db.update(db.configurations)..where(
      (c) => c.id.equals(1),
    )).write(ConfigurationsCompanion(showAds: Value(showInterstitialAds)));
  }
}
