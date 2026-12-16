import 'package:drift/drift.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/dates_helper.dart';
import 'package:on_time/helpers/generic_helper.dart';
import 'package:on_time/helpers/hour_value_calculator.dart';
import 'package:on_time/helpers/points_helper.dart';
import 'package:on_time/models/day_totals.dart';
import 'package:on_time/utils/enums.dart';

class PointsService {
  final AppDatabase db;

  PointsService(this.db);

  Future<List<Point>> getPointsSession(String sessionId) async {
    return await (db.select(db.points)
          ..where((p) => p.sessionId.equals(sessionId))
          ..orderBy([
            (p) => OrderingTerm(expression: p.date, mode: OrderingMode.asc),
          ]))
        .get();
  }

  // points of the calendar day (some can belong to the session of the day before)
  // + points after 00h of the session that started on this day
  Future<List<Point>> getDayPointsForUI(DateTime sessionDate) async {
    return await (db.select(db.points)
          ..where(
            (p) =>
                p.sessionId.equals(GenericHelper.getSessionId(sessionDate)) |
                p.date.isBiggerOrEqualValue(sessionDate) &
                    p.date.isSmallerOrEqualValue(
                      DateTime(
                        sessionDate.year,
                        sessionDate.month,
                        sessionDate.day,
                        23,
                        59,
                      ),
                    ),
          )
          ..orderBy([
            (p) => OrderingTerm(expression: p.date, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<Point?> getLastPoint(DateTime until) {
    return (db.select(db.points)
          ..where((p) => p.date.isSmallerOrEqualValue(until))
          ..orderBy([(p) => OrderingTerm.desc(p.date)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> insertPoint(DateTime date) {
    return db.transaction(() async {
      final pointDate = _withoutSeconds(date);
      final sessionId = await _sessionIdFor(pointDate);

      await db
          .into(db.points)
          .insert(
            PointsCompanion.insert(
              date: pointDate,
              sessionId: sessionId,
              getIn: true, // set by _recalculateSession
            ),
          );

      await _recalculateSession(sessionId);
    });
  }

  Future<void> deletePoint(Point pointToDelete) {
    return db.transaction(() async {
      await (db.delete(db.points)
        ..where((p) => p.id.equals(pointToDelete.id))).go();

      await _recalculateSession(pointToDelete.sessionId);
    });
  }

  Future<void> updatePoint(Point pointToUpdate, DateTime newDate) {
    return db.transaction(() async {
      final pointDate = _withoutSeconds(newDate);
      // date may have changed to another day -> session is decided again, like a new point
      final sessionId = await _sessionIdFor(
        pointDate,
        ignorePointId: pointToUpdate.id,
      );

      await (db.update(db.points)
        ..where((p) => p.id.equals(pointToUpdate.id))).write(
        PointsCompanion(date: Value(pointDate), sessionId: Value(sessionId)),
      );

      await _recalculateSession(sessionId);
      if (sessionId != pointToUpdate.sessionId) {
        await _recalculateSession(pointToUpdate.sessionId);
      }
    });
  }

  DateTime _withoutSeconds(DateTime date) =>
      DateTime(date.year, date.month, date.day, date.hour, date.minute);

  // last point of another day up to 9 hours before -> same session (session going through 00h)
  // it can be a get in or a get out -> a get out followed by a point within 9h is a pause, not a new work day
  Future<String> _sessionIdFor(DateTime date, {int? ignorePointId}) async {
    final sessionId = GenericHelper.getSessionId(date);

    final query =
        db.select(db.points)
          ..where((p) => p.date.isSmallerThanValue(date))
          ..orderBy([(p) => OrderingTerm.desc(p.date)])
          ..limit(1);
    if (ignorePointId != null) {
      query.where((p) => p.id.isNotValue(ignorePointId));
    }
    final lastPoint = await query.getSingleOrNull();

    if (lastPoint != null &&
        lastPoint.sessionId != sessionId &&
        !lastPoint.date.isBefore(
          date.subtract(HourValueCalculator.maxSessionGap),
        )) {
      return lastPoint.sessionId;
    }

    return sessionId;
  }

  Future<void> _recalculateSession(String sessionId) async {
    final points = await getPointsSession(sessionId);

    if (points.isEmpty) {
      await (db.delete(db.sessions)
        ..where((s) => s.sessionId.equals(sessionId))).go();
      return;
    }

    // in / out by chronological order
    for (int i = 0; i < points.length; i++) {
      await (db.update(db.points)..where(
        (p) => p.id.equals(points[i].id),
      )).write(PointsCompanion(getIn: Value(i.isEven)));
    }

    final configs = await db.select(db.configurations).get();
    final hourValueBase = configs.firstOrNull?.hourValueBase ?? 0;
    final rules =
        await (db.select(db.hourValueRules)
          ..orderBy([(r) => OrderingTerm(expression: r.id)])).get();
    final day = GenericHelper.getDateFromSessionId(sessionId);

    final minutesWorked = PointsHelper.getMinutesWorkedSession(points);
    final hourValue = PointsHelper.getHourValueInUseFromRules(
      DateTime.now(),
      day,
      points,
      rules,
      hourValueBase,
    );
    final profit = PointsHelper.getSessionProfit(
      day,
      hourValueBase,
      points,
      rules,
    );

    final existing = await getSessionData(sessionId);
    if (existing == null) {
      await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              sessionId: sessionId,
              day: day,
              minutesWorked: minutesWorked,
              hourValue: Value(hourValue),
              profit: Value(profit),
              workId: const Value(''),
            ),
          );
    } else {
      await (db.update(db.sessions)
        ..where((s) => s.sessionId.equals(sessionId))).write(
        SessionsCompanion(
          day: Value(day),
          minutesWorked: Value(minutesWorked),
          hourValue: Value(hourValue),
          profit: Value(profit),
        ),
      );
    }
  }

  Future<Session?> getSessionData(String sessionId) async {
    return await (db.select(db.sessions)
          ..where((s) => s.sessionId.equals(sessionId))
          ..limit(1))
        .getSingleOrNull();
  }

  // totals by day (week, month) or by month (year)
  Future<Map<DateTime, DayTotals>> getProfitsAsMap(
    AnalysisPeriod mode,
    DateTime start,
    DateTime end,
  ) async {
    switch (mode) {
      case AnalysisPeriod.year:
        final result =
            await db
                .customSelect(
                  '''
  SELECT day, profit, minutes_worked
  FROM sessions
  WHERE session_id LIKE ?
  ORDER BY day
  ''',
                  variables: [Variable.withString('${start.year}%')],
                )
                .get();

        final groupedByMonth = <DateTime, DayTotals>{};

        for (final row in result) {
          final date = row.read<DateTime>('day');
          final monthKey = DateTime(date.year, date.month);

          groupedByMonth[monthKey] =
              (groupedByMonth[monthKey] ?? DayTotals.zero) + _totalsOf(row);
        }

        return groupedByMonth;

      case AnalysisPeriod.week:
        final result =
            await db
                .customSelect(
                  '''
        SELECT day, profit, minutes_worked
        FROM sessions
        WHERE day BETWEEN ? AND ?
        ''',
                  variables: [
                    Variable.withDateTime(start),
                    Variable.withDateTime(
                      DatesHelper.addDays(
                        end,
                        1,
                      ).add(const Duration(seconds: -1)),
                    ), // end of the day
                  ],
                )
                .get();

        return {
          for (final row in result)
            DatesHelper.getSessionFromDate(
              row.read<DateTime>('day'),
            ): _totalsOf(row),
        };

      case AnalysisPeriod.month:
        final result =
            await db
                .customSelect(
                  '''
        SELECT day, profit, minutes_worked
        FROM sessions
        WHERE day BETWEEN ? AND ?
        ORDER BY day
        ''',
                  variables: [
                    Variable.withDateTime(start),
                    Variable.withDateTime(
                      DatesHelper.addDays(
                        end,
                        1,
                      ).add(const Duration(seconds: -1)),
                    ), // end of the day
                  ],
                )
                .get();

        return {
          for (final row in result)
            if (row.read<int>('minutes_worked') > 0)
              DatesHelper.getSessionFromDate(
                row.read<DateTime>('day'),
              ): _totalsOf(row),
        };
    }
  }

  DayTotals _totalsOf(QueryRow row) => DayTotals(
    minutesWorked: row.read<int>('minutes_worked'),
    profit: row.read<double>('profit'),
  );
}
