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
  static HourValueRule? fromRow(HourValueRuleRow row) {
    final value = row.hourValue;
    HourValueRule? rule;

    if (value != null) {
      switch (row.ruleDescription) {
        case HourValueRuleLabels.dayWeekRule:
          final index = CommonObjs.daysOfWeek.indexOf(row.dayOfWeek ?? '');
          if (index >= 0) {
            rule = DayOfWeekRule(
              id: row.id,
              hourValue: value,
              weekday: index + 1, // daysOfWeek starts at monday
            );
          }
        case HourValueRuleLabels.valueAfterXScheduleRule:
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
        case HourValueRuleLabels.valueAfterXHoursRule:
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

  static List<HourValueRule> fromRows(Iterable<HourValueRuleRow> rows) =>
      rows.map(fromRow).nonNulls.toList();

  // what makes two rules the same -> only one rule per day of the week, per time of day and per hours worked
  static String? keyOf({
    required String? description,
    String? dayOfWeek,
    DateTime? afterSchedule,
    int? afterMinutesWorked,
  }) {
    return switch (description) {
      HourValueRuleLabels.dayWeekRule when dayOfWeek != null =>
        'day:$dayOfWeek',
      HourValueRuleLabels.valueAfterXScheduleRule when afterSchedule != null =>
        'time:${afterSchedule.hour}:${afterSchedule.minute}',
      HourValueRuleLabels.valueAfterXHoursRule
          when afterMinutesWorked != null =>
        'hours:$afterMinutesWorked',
      _ => null,
    };
  }

  static String? _keyOfRow(HourValueRuleRow row) => keyOf(
    description: row.ruleDescription,
    dayOfWeek: row.dayOfWeek,
    afterSchedule: row.afterSchedule,
    afterMinutesWorked: row.afterMinutesWorked,
  );

  // a saved rule has the same key (the rule being edited doesn't count)
  static bool hasDuplicate(
    String? key,
    List<HourValueRuleRow> saved, {
    int? ignoreId,
  }) =>
      key != null && saved.any((r) => r.id != ignoreId && _keyOfRow(r) == key);

  // rules repeating an older one (saved before the validation existed) -> not used, the oldest one is
  static Set<int> unusedDuplicateIds(List<HourValueRuleRow> rows) {
    final seen = <String>{};
    final unused = <int>{};

    for (final row in [...rows]..sort((a, b) => a.id.compareTo(b.id))) {
      final key = _keyOfRow(row);
      if (key == null) continue;
      if (!seen.add(key)) unused.add(row.id);
    }

    return unused;
  }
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
