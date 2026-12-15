import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/hour_value_calculator.dart';
import 'package:on_time/layout/themes.dart';
import 'package:on_time/layout/widgets/value_rule_modal.dart';
import 'package:on_time/models/hour_value_rule.dart';
import 'package:on_time/utils/labels.dart';

HourValueRuleRow dayRule(int id, String day, {double value = 30}) =>
    HourValueRuleRow(
      id: id,
      ruleDescription: HourValueRuleLabels.dayWeekRule,
      hourValue: value,
      dayOfWeek: day,
      afterMinutesWorked: 0,
    );

HourValueRuleRow hoursRule(int id, int minutes, double value) =>
    HourValueRuleRow(
      id: id,
      ruleDescription: HourValueRuleLabels.valueAfterXHoursRule,
      hourValue: value,
      afterMinutesWorked: minutes,
    );

// what the modal returned when it closed
class ModalResult {
  bool closed = false;
  HourValueRulesCompanion? rule;
}

void main() {
  group('Regras repetidas', () {
    String? dayKey(String day) => HourValueRule.keyOf(
      description: HourValueRuleLabels.dayWeekRule,
      dayOfWeek: day,
    );

    test('Mesmo dia da semana e repetido, outro dia nao', () {
      final saved = [dayRule(1, 'sunday'), hoursRule(2, 240, 12)];

      expect(HourValueRule.hasDuplicate(dayKey('sunday'), saved), true);
      expect(HourValueRule.hasDuplicate(dayKey('monday'), saved), false);
      // editing the sunday rule itself is not a duplicate
      expect(
        HourValueRule.hasDuplicate(dayKey('sunday'), saved, ignoreId: 1),
        false,
      );
    });

    test('Mesmas horas trabalhadas e repetido', () {
      final key = HourValueRule.keyOf(
        description: HourValueRuleLabels.valueAfterXHoursRule,
        afterMinutesWorked: 240,
      );

      expect(HourValueRule.hasDuplicate(key, [hoursRule(2, 240, 12)]), true);
      expect(HourValueRule.hasDuplicate(key, [hoursRule(2, 360, 12)]), false);
    });

    test('Repetidas ja guardadas: so a mais antiga e usada', () {
      final rows = [
        dayRule(7, 'sunday', value: 99),
        dayRule(3, 'sunday'),
        hoursRule(4, 240, 12),
        hoursRule(9, 240, 50),
      ];

      expect(HourValueRule.unusedDuplicateIds(rows), {7, 9});

      // the calculation also uses the oldest one
      final calculator = HourValueCalculator(
        sessionDate: DateTime(2026, 11, 2), // monday
        rules: HourValueRule.fromRows(rows),
        baseValue: 10,
      );
      final points = [
        Point(
          id: 1,
          date: DateTime(2026, 11, 2, 8),
          sessionId: '',
          getIn: true,
        ),
        Point(
          id: 2,
          date: DateTime(2026, 11, 2, 13),
          sessionId: '',
          getIn: false,
        ),
      ];
      expect(calculator.profit(points), 4 * 10 + 1 * 12);
    });
  });

  group('Modal das regras', () {
    Future<ModalResult> openModal(
      WidgetTester tester, {
      HourValueRuleRow? currentRule,
      List<HourValueRuleRow> savedRules = const [],
    }) async {
      final result = ModalResult();

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed: () async {
                      result.rule =
                          await showModalBottomSheet<HourValueRulesCompanion>(
                            context: context,
                            isScrollControlled: true,
                            builder:
                                (_) => ValueRuleModal(
                                  currentRule: currentRule,
                                  savedRules: savedRules,
                                ),
                          );
                      result.closed = true;
                    },
                    child: const Text('open'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      return result;
    }

    final saveButton = find.widgetWithText(ElevatedButton, Labels.save);
    bool canSave(WidgetTester tester) =>
        tester.widget<ElevatedButton>(saveButton).onPressed != null;

    testWidgets('Regra nova incompleta: guardar desativado', (tester) async {
      await openModal(tester);

      expect(canSave(tester), false);
    });

    testWidgets('Editar devolve a regra com o id (antes falhava sempre)', (
      tester,
    ) async {
      final rule = dayRule(5, 'monday', value: 25);
      final result = await openModal(
        tester,
        currentRule: rule,
        savedRules: [rule],
      );

      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(result.closed, true);
      expect(result.rule!.id.value, 5);
      expect(result.rule!.dayOfWeek.value, 'monday');
      expect(result.rule!.hourValue.value, 25);
    });

    testWidgets('Mudar para um dia que ja tem regra: aviso e nao guarda', (
      tester,
    ) async {
      final sunday = dayRule(1, 'sunday');
      final monday = dayRule(5, 'monday');
      await openModal(
        tester,
        currentRule: monday,
        savedRules: [sunday, monday],
      );

      expect(canSave(tester), true);
      expect(find.text(HourValueRuleLabels.duplicateRuleMsg), findsNothing);

      // day dropdown -> sunday
      await tester.tap(find.text('monday'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('sunday').last);
      await tester.pumpAndSettle();

      expect(find.text(HourValueRuleLabels.duplicateRuleMsg), findsOneWidget);
      expect(canSave(tester), false);
    });
  });
}
