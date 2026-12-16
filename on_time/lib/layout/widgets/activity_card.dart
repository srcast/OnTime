import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/dates_helper.dart';
import 'package:on_time/helpers/generic_helper.dart';
import 'package:on_time/utils/colors.dart';
import 'package:on_time/utils/labels.dart';

class ActivityCard extends StatelessWidget {
  final Point point;
  final int index;
  final DateTime day; // day shown on screen

  const ActivityCard({
    super.key,
    required this.point,
    required this.index,
    required this.day,
  });

  @override
  Widget build(BuildContext context) {
    // > 0: point after 00h, seen on the day its session started
    final daysAfter =
        DateTime.utc(
          point.date.year,
          point.date.month,
          point.date.day,
        ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;

    String? hint;
    if (daysAfter > 0) {
      hint = Labels.nextDay.tr();
    } else if (point.sessionId != GenericHelper.getSessionId(point.date)) {
      hint = Labels.sessionOfDay.tr(
        args: [
          DateFormat.MMMd(
            Localizations.localeOf(context).toString(),
          ).format(GenericHelper.getDateFromSessionId(point.sessionId)),
        ],
      );
    }

    return Column(
      children: [
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            leading: Icon(
              point.getIn ? Icons.login : Icons.logout,
              color: point.getIn ? AppColors.softGreen : AppColors.red,
            ),
            title: Text(point.getIn ? Labels.getIn.tr() : Labels.getOut.tr()),
            subtitle:
                hint == null
                    ? null
                    : Text(
                      hint,
                      style: const TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
            trailing: Text(
              DatesHelper.getTimeFromDate(point.date),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}
