import 'package:drift/drift.dart' as drift;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/generic_helper.dart';
import 'package:on_time/layout/themes.dart';
import 'package:on_time/layout/widgets/numeric_keyboard.dart';
import 'package:on_time/models/hour_value_rule.dart';
import 'package:on_time/utils/colors.dart';
import 'package:on_time/utils/common_objs.dart';
import 'package:on_time/utils/labels.dart';

class ValueRuleModal extends StatefulWidget {
  final HourValuePolitic? currentRule;
  final List<HourValuePolitic> savedRules; // to not allow repeated rules
  const ValueRuleModal({
    super.key,
    this.currentRule,
    this.savedRules = const [],
  });

  @override
  State<ValueRuleModal> createState() => _ValueRuleModal();
}

class _ValueRuleModal extends State<ValueRuleModal> {
  late HourValuePolitic? currentRule = widget.currentRule;
  String? ruleDescription;
  String? ruleDay;
  double ruleValue = 0;
  TimeOfDay? ruleHour;
  TimeOfDay? workStartAtSchedule;
  bool isEdit = false;

  @override
  void initState() {
    super.initState();
    if (currentRule != null) {
      isEdit = true;
      ruleDescription = currentRule?.ruleDescription;
      ruleDay = currentRule?.dayOffWeek;
      ruleValue = currentRule?.hourValue ?? 0;

      // a saved rule may have missing fields -> they stay empty to be filled
      final minutes = currentRule?.afterMinutesWorked;
      final after = currentRule?.afterSchedule;
      final workStart = currentRule?.workStartAt;
      if (ruleDescription == HourValueRules.valueAfterXHoursRule &&
          minutes != null) {
        ruleHour = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
      } else if (ruleDescription == HourValueRules.valueAfterXScheduleRule) {
        if (after != null) ruleHour = TimeOfDay.fromDateTime(after);
        if (workStart != null) {
          workStartAtSchedule = TimeOfDay.fromDateTime(workStart);
        }
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _openNumericKeyboard(BuildContext context) async {
    final result = await NumericKeyboard.show(
      context,
      value: ruleValue.toString(),
    );

    if (result != null) {
      _setHourValueRule(result);
    }
  }

  Future<void> _setHourValueRule(double val) async {
    setState(() {
      ruleValue = val;
    });
  }

  Future<void> _pickTime(
    StateSetter setModalState, {
    bool isWorkStartSchedule = false,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: ruleHour ?? TimeOfDay(hour: 0, minute: 0),
    );
    if (picked != null) {
      setModalState(
        () =>
            isWorkStartSchedule
                ? workStartAtSchedule = picked
                : ruleHour = picked,
      );
    }
  }

  // rule from the fields, null while a field the type needs is missing
  HourValuePoliticsCompanion? _buildRule() {
    final description = ruleDescription;
    if (description.isNullOrEmpty || ruleValue <= 0) return null;

    DateTime? asDate(TimeOfDay? time) =>
        time == null ? null : DateTime(0, 1, 1, time.hour, time.minute);

    final isDay = description == HourValueRules.dayWeekRule;
    final isHours = description == HourValueRules.valueAfterXHoursRule;
    final isTime = description == HourValueRules.valueAfterXScheduleRule;

    if (isDay && ruleDay.isNullOrEmpty) return null;
    if (isHours && (ruleHour == null || _minutes(ruleHour!) == 0)) return null;
    if (isTime && (ruleHour == null || workStartAtSchedule == null)) {
      return null;
    }

    return HourValuePoliticsCompanion(
      // editing -> same row
      id: isEdit ? drift.Value(currentRule!.id) : const drift.Value.absent(),
      ruleDescription: drift.Value(description!),
      hourValue: drift.Value(ruleValue),
      // only the fields of the type, the others cleared (type may have changed while editing)
      dayOffWeek: drift.Value(isDay ? ruleDay : null),
      afterMinutesWorked: drift.Value(isHours ? _minutes(ruleHour!) : 0),
      afterSchedule: drift.Value(isTime ? asDate(ruleHour) : null),
      workStartAt: drift.Value(isTime ? asDate(workStartAtSchedule) : null),
    );
  }

  int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  // same day / time / hours as another saved rule -> only one is allowed
  bool _isDuplicate(HourValuePoliticsCompanion rule) {
    final key = HourValueRule.keyOf(
      description: rule.ruleDescription.value,
      dayOffWeek: rule.dayOffWeek.value,
      afterSchedule: rule.afterSchedule.value,
      afterMinutesWorked: rule.afterMinutesWorked.value,
    );

    return HourValueRule.hasDuplicate(
      key,
      widget.savedRules,
      ignoreId: currentRule?.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: StatefulBuilder(
        builder: (context, setModalState) {
          final rule = _buildRule();
          final isDuplicate = rule != null && _isDuplicate(rule);
          final canSave = rule != null && !isDuplicate;

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  HourValueRules.newRule.tr(),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 16),

                // Regra
                DropdownButtonFormField<String>(
                  initialValue: ruleDescription,
                  decoration: InputDecoration(
                    labelText: HourValueRules.ruleType.tr(),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items:
                      CommonObjs.hourValueRulesDescriptions
                          .map(
                            (regra) => DropdownMenuItem(
                              value: regra,
                              child: Text(regra.tr()),
                            ),
                          )
                          .toList(),
                  onChanged: (value) {
                    setModalState(() => ruleDescription = value);
                  },
                ),
                SizedBox(height: 16),

                // Campo condicional
                if (ruleDescription == HourValueRules.dayWeekRule) ...[
                  DropdownButtonFormField<String>(
                    initialValue: ruleDay,
                    decoration: InputDecoration(
                      labelText: HourValueRules.dayOfWeek.tr(),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items:
                        CommonObjs.daysOfWeek.map((day) {
                          return DropdownMenuItem(
                            value: day,
                            child: Text(day.tr()),
                          );
                        }).toList(),
                    onChanged: (value) {
                      setModalState(() => ruleDay = value);
                    },
                  ),
                ] else ...[
                  InkWell(
                    onTap: () => _pickTime(setModalState),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText:
                            ruleDescription ==
                                    HourValueRules.valueAfterXHoursRule
                                ? HourValueRules.afterXHours.tr()
                                : HourValueRules.afterXSchedule.tr(),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        ruleHour != null
                            ? ruleHour!.format(context)
                            : HourValueRules.selectSchedule.tr(),
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ],
                SizedBox(height: 16),

                // if rule choosen is after schedule, we need to say at what time the work starts
                if (ruleDescription ==
                    HourValueRules.valueAfterXScheduleRule) ...[
                  InkWell(
                    onTap:
                        () =>
                            _pickTime(setModalState, isWorkStartSchedule: true),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: HourValueRules.workStartsAt.tr(),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        workStartAtSchedule != null
                            ? workStartAtSchedule!.format(context)
                            : HourValueRules.selectSchedule.tr(),
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  SizedBox(height: 16),
                ],

                GestureDetector(
                  onTap: () => _openNumericKeyboard(context),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: HourValueRules.hourValue.tr(),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          GenericHelper.getCurrencyFormat(ruleValue),
                          style: TextStyle(fontSize: 16),
                        ),
                        const Icon(Icons.edit, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
                if (isDuplicate) ...[
                  SizedBox(height: 12),
                  Text(
                    HourValueRules.duplicateRuleMsg.tr(),
                    style: TextStyle(color: AppColors.deleteButton),
                  ),
                ],
                SizedBox(height: 24),

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        Labels.cancel.tr(),
                        style: TextStyle(color: context.colors.actionsText),
                      ),
                    ),
                    SizedBox(width: 8),
                    ElevatedButton(
                      // disabled while incomplete or repeated
                      onPressed:
                          canSave ? () => Navigator.pop(context, rule) : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.softGreen,
                        disabledBackgroundColor: AppColors.greenDisabled,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        Labels.save.tr(),
                        style: TextStyle(color: AppColors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
