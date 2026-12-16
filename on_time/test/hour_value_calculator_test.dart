import 'package:flutter_test/flutter_test.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/hour_value_calculator.dart';
import 'package:on_time/models/hour_value_rule.dart';
import 'package:on_time/utils/labels.dart';

void main() {
  final monday = DateTime(2026, 11, 2);
  final sunday = DateTime(2026, 11, 8);

  // rules: after 20h -> 15, after 01h (work starts 18h) -> 20, after 4h worked -> 12, sunday -> 30
  const after20h = AfterTimeOfDayRule(
    id: 1,
    hourValue: 15,
    minuteOfDay: 20 * 60,
    workStartMinuteOfDay: 18 * 60,
  );
  const after01h = AfterTimeOfDayRule(
    id: 2,
    hourValue: 20,
    minuteOfDay: 60,
    workStartMinuteOfDay: 18 * 60,
  );
  const after4h = AfterHoursWorkedRule(id: 3, hourValue: 12, afterMinutes: 240);
  const onSunday = DayOfWeekRule(
    id: 4,
    hourValue: 30,
    weekday: DateTime.sunday,
  );

  HourValueCalculator calculator(DateTime day, List<HourValueRule> rules) =>
      HourValueCalculator(sessionDate: day, rules: rules, baseValue: 10);

  List<Point> points(DateTime day, List<(int, int)> hourMinutes) {
    var id = 0;
    return [
      for (final (h, m) in hourMinutes)
        Point(
          id: ++id,
          // hours >= 24 -> next day
          date: DateTime(day.year, day.month, day.day, h, m),
          sessionId: '',
          getIn: id.isOdd,
        ),
    ];
  }

  group('Regras de horario', () {
    test('Entrada depois da hora da regra: sessao toda ao valor da regra', () {
      final profit = calculator(monday, [
        after20h,
      ]).profit(points(monday, [(21, 0), (23, 0)]));

      expect(profit, 30); // 2h * 15 (before: base value)
    });

    test('Entrada exatamente a hora da regra', () {
      final profit = calculator(monday, [
        after20h,
      ]).profit(points(monday, [(20, 0), (21, 0)]));

      expect(profit, 15);
    });

    test('Regra depois da meia-noite pertence ao dia seguinte', () {
      final profit = calculator(monday, [
        after20h,
        after01h,
      ]).profit(points(monday, [(19, 0), (26, 0)])); // 19h -> 02h

      expect(profit, 10 + 5 * 15 + 20); // 19-20 base, 20-01 at 15, 01-02 at 20
    });

    test('Regras de horario anulam as de horas trabalhadas', () {
      final profit = calculator(monday, [
        after20h,
        after4h,
      ]).profit(points(monday, [(12, 0), (22, 0)]));

      expect(profit, 8 * 10 + 2 * 15);
    });
  });

  group('Prioridades', () {
    test('Dia da semana: sessao toda a esse valor', () {
      final profit = calculator(sunday, [
        after20h,
        after4h,
        onSunday,
      ]).profit(points(sunday, [(19, 0), (23, 0)]));

      expect(profit, 4 * 30);
    });

    test('Dia da sessao e o dia em que comeca', () {
      final saturday = DateTime(2026, 11, 7);
      final profit = calculator(saturday, [
        onSunday,
      ]).profit(points(saturday, [(22, 0), (26, 0)])); // ends sunday 02h

      expect(profit, 4 * 10);
    });

    test('Duas regras para o mesmo dia: vale a primeira criada', () {
      const sundayLater = DayOfWeekRule(
        id: 9,
        hourValue: 99,
        weekday: DateTime.sunday,
      );
      final calc = calculator(sunday, [sundayLater, onSunday]);

      expect(calc.valueInUse([], DateTime(2026, 11, 8, 10)), 30);
    });
  });

  group('Valor em uso', () {
    test('Sessao aberta com regra de horas: conta ate agora', () {
      final value = calculator(monday, [
        after4h,
      ]).valueInUse(points(monday, [(8, 0)]), DateTime(2026, 11, 2, 13));

      expect(value, 12); // 5h worked until now (before: base value)
    });

    test('Sessao aberta com regra de horario: usa a hora atual', () {
      final value = calculator(monday, [
        after20h,
      ]).valueInUse(points(monday, [(18, 0)]), DateTime(2026, 11, 2, 20, 30));

      expect(value, 15); // before: base value (compared with the 18h check-in)
    });

    test('Entrada esquecida ontem: conta a hora da entrada, nao a atual', () {
      final value = calculator(monday, [
        after20h,
      ]).valueInUse(points(monday, [(18, 0)]), DateTime(2026, 11, 3, 14));

      expect(value, 10); // before: 15, as if still working since yesterday
    });

    test('Entrada da vespera ha menos de 9h: sessao ainda em curso', () {
      final value = calculator(monday, [
        after20h,
      ]).valueInUse(points(monday, [(18, 0)]), DateTime(2026, 11, 3, 1));

      expect(value, 15);
    });

    test('Sessao fechada: valor no fim da sessao', () {
      final value = calculator(monday, [after20h]).valueInUse(
        points(monday, [(18, 0), (19, 0)]),
        DateTime(2026, 11, 2, 23),
      );

      expect(value, 10);
    });

    test('Lucro nao conta uma entrada ainda aberta', () {
      final profit = calculator(
        monday,
        [],
      ).profit(points(monday, [(8, 0), (12, 0), (13, 0)]));

      expect(profit, 40);
    });
  });

  test('Registos invalidos sao ignorados em vez de rebentar', () {
    HourValueRuleRow row(
      int id,
      String description, {
      String? day,
      DateTime? after,
      DateTime? workStart,
      int? minutes,
      double? value = 15,
    }) => HourValueRuleRow(
      id: id,
      ruleDescription: description,
      hourValue: value,
      dayOfWeek: day,
      afterSchedule: after,
      workStartAt: workStart,
      afterMinutesWorked: minutes,
    );

    final rules = HourValueRule.fromRows([
      row(
        1,
        HourValueRuleLabels.valueAfterXScheduleRule,
        after: DateTime(0, 1, 1, 20),
      ), // no work start
      row(2, HourValueRuleLabels.dayWeekRule, day: 'someday'),
      row(3, HourValueRuleLabels.valueAfterXHoursRule, minutes: 0),
      row(4, HourValueRuleLabels.dayWeekRule, day: 'sunday', value: null),
      row(5, 'unknown'),
      row(6, HourValueRuleLabels.dayWeekRule, day: 'monday'), // valid
    ]);

    expect(rules.length, 1);
    expect(rules.single, isA<DayOfWeekRule>());
    expect((rules.single as DayOfWeekRule).weekday, DateTime.monday);
    expect(rules.single.id, 6);
  });
}
