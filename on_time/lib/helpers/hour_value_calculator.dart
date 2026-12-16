import 'package:flutter/material.dart' show DateUtils;
import 'package:on_time/database/database.dart';
import 'package:on_time/models/hour_value_rule.dart';

// one place for the hour value rules -> used for the session profit and for the hour value in use
//
// priority (only one kind applies to a session):
// 1. day of the week of the session (day it starts) -> whole session at that value
// 2. after time of day rules -> from each rule's time on
// 3. after hours worked rules -> from each amount of minutes worked on
// 4. base value
//
// worked time is priced minute by minute (points have no seconds), so every change of value lands exactly on its minute
class HourValueCalculator {
  HourValueCalculator({
    required DateTime sessionDate,
    required List<HourValueRule> rules,
    required this.baseValue,
  }) : _sessionDate = sessionDate,
       _dayRule = _firstById(
         rules.whereType<DayOfWeekRule>().where(
           (r) => r.weekday == sessionDate.weekday,
         ),
       ),
       // repeated rules (same time / same hours) -> the oldest one is used: ties ordered by id desc, last wins
       _timeRules = [
         for (final r in rules.whereType<AfterTimeOfDayRule>())
           (id: r.id, start: r.startFor(sessionDate), value: r.hourValue),
       ]..sort(
         (a, b) =>
             a.start != b.start
                 ? a.start.compareTo(b.start)
                 : b.id.compareTo(a.id),
       ),
       _hoursRules =
           rules.whereType<AfterHoursWorkedRule>().toList()..sort(
             (a, b) =>
                 a.afterMinutes != b.afterMinutes
                     ? a.afterMinutes.compareTo(b.afterMinutes)
                     : b.id.compareTo(a.id),
           );

  // a point of another day joins the session up to this long after its last point
  // 9h so that night shifts without pauses stay in one session
  static const maxSessionGap = Duration(hours: 9);

  final double baseValue;
  final DateTime _sessionDate;
  final DayOfWeekRule? _dayRule;
  final List<({int id, DateTime start, double value})> _timeRules;
  final List<AfterHoursWorkedRule> _hoursRules;

  // profit of the closed periods of work (an open check-in is not counted yet)
  double profit(List<Point> points) {
    final intervals = _intervals(points);
    if (intervals.isEmpty) return 0;

    final timeRulesApply = _timeRulesApplyBefore(intervals.last.end);
    double profit = 0;
    int workedBefore = 0;

    for (final interval in intervals) {
      final minutes = interval.end.difference(interval.start).inMinutes;

      // minutes in a row with the same value -> minutes * value / 60 (avoids float error of adding minute by minute)
      double? runValue;
      int runMinutes = 0;
      for (int i = 0; i < minutes; i++) {
        final minute = interval.start.add(Duration(minutes: i));
        final value = _valueAt(minute, workedBefore, timeRulesApply);
        if (value != runValue && runMinutes > 0) {
          profit += runMinutes * runValue! / 60;
          runMinutes = 0;
        }
        runValue = value;
        runMinutes++;
        workedBefore++;
      }
      if (runMinutes > 0) profit += runMinutes * runValue! / 60;
    }

    return profit;
  }

  // hour value at the moment: now if the session is running (or has no points), else at its last point
  double valueInUse(List<Point> points, DateTime now) {
    final sorted = _sorted(points);
    // open check-in that can't get its check-out anymore (forgotten) -> not running
    final isOpen =
        sorted.length.isOdd &&
        (DateUtils.isSameDay(now, _sessionDate) ||
            now.difference(sorted.last.date) <= maxSessionGap);
    final at = sorted.isEmpty || isOpen ? now : sorted.last.date;

    final intervals = _intervals(sorted, openUntil: isOpen ? now : null);
    final worked = intervals.fold<int>(
      0,
      (sum, i) => sum + i.end.difference(i.start).inMinutes,
    );

    // the minute starting at "at" counts -> a rule starting exactly now applies
    final timeRulesApply = _timeRulesApplyBefore(
      at.add(const Duration(minutes: 1)),
    );

    return _valueAt(at, worked, timeRulesApply);
  }

  double _valueAt(DateTime minute, int workedBefore, bool timeRulesApply) {
    final dayRule = _dayRule;
    if (dayRule != null) return dayRule.hourValue;

    if (timeRulesApply) {
      // latest rule already started
      final started = _timeRules.where((r) => !r.start.isAfter(minute));
      return started.isEmpty ? baseValue : started.last.value;
    }

    final reached = _hoursRules.where((r) => r.afterMinutes <= workedBefore);
    return reached.isEmpty ? baseValue : reached.last.hourValue;
  }

  // time rules are used when the work goes past one of them, even if it started after the rule time
  // (ex: rule after 20h, check in at 21h -> everything at the rule value)
  bool _timeRulesApplyBefore(DateTime end) =>
      _timeRules.any((r) => r.start.isBefore(end));

  static List<({DateTime start, DateTime end})> _intervals(
    List<Point> points, {
    DateTime? openUntil,
  }) {
    final sorted = _sorted(points);
    final intervals = [
      for (int i = 1; i < sorted.length; i += 2)
        (start: sorted[i - 1].date, end: sorted[i].date),
    ];

    if (openUntil != null &&
        sorted.length.isOdd &&
        openUntil.isAfter(sorted.last.date)) {
      intervals.add((start: sorted.last.date, end: openUntil));
    }

    return intervals;
  }

  static List<Point> _sorted(List<Point> points) =>
      [...points]..sort((a, b) => a.date.compareTo(b.date));

  static T? _firstById<T extends HourValueRule>(Iterable<T> rules) {
    T? first;
    for (final rule in rules) {
      if (first == null || rule.id < first.id) first = rule;
    }
    return first;
  }
}
