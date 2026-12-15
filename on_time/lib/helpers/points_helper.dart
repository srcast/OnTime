import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/hour_value_calculator.dart';
import 'package:on_time/models/hour_value_rule.dart';

class PointsHelper {
  static int getMinutesWorkedSession(List<Point> points) {
    if (points.isEmpty) return 0;

    int lastPoint = points.length % 2 == 0 ? points.length : points.length - 1;
    int minutesWorked = 0;

    for (int i = lastPoint - 1; i >= 0; i -= 2) {
      minutesWorked += points[i].date.difference(points[i - 1].date).inMinutes;
    }

    return minutesWorked;
  }

  // rules from the table -> HourValueCalculator (same rules for profit and hour value in use)

  static double getSessionProfit(
    DateTime sessionDate,
    double valueHourBase,
    List<Point> sessionPoints,
    List<HourValueRuleRow> rules,
  ) {
    return HourValueCalculator(
      sessionDate: sessionDate,
      rules: HourValueRule.fromRows(rules),
      baseValue: valueHourBase,
    ).profit(sessionPoints);
  }

  static double getHourValueInUseFromRules(
    DateTime currentDate,
    DateTime sessionDate,
    List<Point> sessionPoints,
    List<HourValueRuleRow> rules,
    double hourValueBase,
  ) {
    return HourValueCalculator(
      sessionDate: sessionDate,
      rules: HourValueRule.fromRows(rules),
      baseValue: hourValueBase,
    ).valueInUse(sessionPoints, currentDate);
  }
}
