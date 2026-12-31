import 'package:flutter/material.dart';
import 'package:InstiApp/src/utils/responsive.dart';
import './datesRowWidget.dart';
import './daysOfWeekWidget.dart';

class MonthDateUtils {
  static List<DateTime> getDaysOfMonth(DateTime month) {
    final firstDay = DateTime(month.year, month.month);
    final leadingDays = firstDay.weekday % 7;
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    final cellCount = leadingDays + lastDay > 35 ? 42 : 35;

    return List.generate(
      cellCount,
      (index) => DateTime(month.year, month.month, 1 - leadingDays + index),
    );
  }
}

class MonthViewWidget extends StatelessWidget {
  final int
      monthOffset; // 0 for current month, -1 for last month, 1 for next month, etc.
  final ValueChanged<DateTime>? onDateSelected;

  const MonthViewWidget(
      {Key? key, required this.monthOffset, this.onDateSelected})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = DateTime(now.year, now.month + monthOffset);
    final monthDays = MonthDateUtils.getDaysOfMonth(month);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Responsive.width(3, context),
          children: [
            const DaysOfWeekWidget(),
            for (var start = 0; start < monthDays.length; start += 7)
              DatesRowWidget(
                datesArray: monthDays.sublist(start, start + 7),
                visibleMonth: month,
                onDateSelected: onDateSelected,
              ),
          ],
        ),
      ),
    );
  }
}
