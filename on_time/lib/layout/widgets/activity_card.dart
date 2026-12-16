import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:on_time/database/database.dart';
import 'package:on_time/helpers/dates_helper.dart';
import 'package:on_time/utils/colors.dart';
import 'package:on_time/utils/labels.dart';

class ActivityCard extends StatelessWidget {
  final Point point;
  final int index;

  const ActivityCard({super.key, required this.point, required this.index});

  @override
  Widget build(BuildContext context) {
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
