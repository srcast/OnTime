import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/app_feedback.dart';
import 'package:on_time/helpers/dates_helper.dart';
import 'package:on_time/utils/common_objs.dart';
import 'package:on_time/utils/labels.dart';

// special hour value rules -> one class per type, only with the fields that type needs
sealed class HourValueRule {
  const HourValueRule({required this.id, required this.hourValue});

  final int id;
  final double hourValue;

  // table row -> rule. Invalid rows (missing fields) are logged and ignored, they never break the calculation
  static HourValueRule? fromRow(HourValuePolitic row) {
    final value = row.hourValue;
    HourValueRule? rule;

    if (value != null) {
      switch (row.ruleDescription) {
        case HourValueRules.dayWeekRule:
          final index = CommonObjs.daysOfWeek.indexOf(row.dayOffWeek ?? '');
          if (index >= 0) {
            rule = DayOfWeekRule(
              id: row.id,
              hourValue: value,
              weekday: index + 1, // daysOfWeek starts at monday
            );
          }
        case HourValueRules.valueAfterXScheduleRule:
          final after = row.afterSchedule;
          final workStart = row.workStartAt;
          if (after != null && workStart != null) {
            rule = AfterTimeOfDayRule(
              id: row.id,
              hourValue: value,
              minuteOfDay: after.hour * 60 + after.minute,
              workStartMinuteOfDay: workStart.hour * 60 + workStart.minute,
            );
          }
        case HourValueRules.valueAfterXHoursRule:
          final minutes = row.afterMinutesWorked;
          if (minutes != null && minutes > 0) {
            rule = AfterHoursWorkedRule(
              id: row.id,
              hourValue: value,
              afterMinutes: minutes,
            );
          }
      }
    }

    if (rule == null) {
      AppFeedback.logError(
        'HourValueRule.fromRow',
        StateError('Invalid hour value rule ignored (id ${row.id})'),
        StackTrace.current,
      );
    }

    return rule;
  }

  static List<HourValueRule> fromRows(Iterable<HourValuePolitic> rows) =>
      rows.map(fromRow).nonNulls.toList();
}

// whole session at this value when it starts on this day of the week
final class DayOfWeekRule extends HourValueRule {
  const DayOfWeekRule({
    required super.id,
    required super.hourValue,
    required this.weekday,
  });

  final int weekday; // DateTime.monday ... DateTime.sunday
}

// worked time after this time of day at this value
final class AfterTimeOfDayRule extends HourValueRule {
  const AfterTimeOfDayRule({
    required super.id,
    required super.hourValue,
    required this.minuteOfDay,
    required this.workStartMinuteOfDay,
  });

  final int minuteOfDay;
  // usual start of work -> a rule time before it belongs to the next day (ex: work at 18h, rule at 01h)
  final int workStartMinuteOfDay;

  // moment the rule starts in the session of that day
  DateTime startFor(DateTime sessionDay) {
    final start = DateTime(
      sessionDay.year,
      sessionDay.month,
      sessionDay.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    );

    return minuteOfDay < workStartMinuteOfDay
        ? DatesHelper.addDays(start, 1)
        : start;
  }
}

// worked time after this amount of minutes worked in the session at this value
final class AfterHoursWorkedRule extends HourValueRule {
  const AfterHoursWorkedRule({
    required super.id,
    required super.hourValue,
    required this.afterMinutes,
  });

  final int afterMinutes;
}
