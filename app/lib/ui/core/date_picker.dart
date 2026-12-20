import 'package:material_ui/material_ui.dart';

import 'calendar.dart';
import 'limits.dart';

Future<DateTime?> pickDate(BuildContext context, DateTime initial) {
  final now = DateTime.now();
  final day = dayStart(initial);
  final defaultFirst = DateTime(now.year - datePickerYearsBack);
  final defaultLast = DateTime(now.year + datePickerYearsAhead);
  return showDatePicker(
    context: context,
    initialDate: day,
    firstDate: day.isBefore(defaultFirst) ? day : defaultFirst,
    lastDate: day.isAfter(defaultLast) ? day : defaultLast,
  );
}
