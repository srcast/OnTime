import 'package:on_time/utils/labels.dart';

enum AnalysisMapEntriesEnum { minutesWorked, profit }

// period shown in the analysis page
enum AnalysisPeriod {
  week(AnalysisPeriodLabels.week),
  month(AnalysisPeriodLabels.month),
  year(AnalysisPeriodLabels.year);

  const AnalysisPeriod(this.label);

  final String label; // translation key
}

enum AppThemeMode { light, dark, system }

enum LanguageOptions { english, portuguese, french }

enum TutorialIdentifiers {
  checkIn,
  listItem,
  editPoint,
  deletePoint,
  configOption,
  hourValueInput,
  saveHourValue,
  specialRules,
}
