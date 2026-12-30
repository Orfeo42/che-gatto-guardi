import 'package:material_ui/material_ui.dart';

import 'calendar.dart';
import 'limits.dart';

Future<DateTime?> pickDate(
  BuildContext context,
  DateTime initial, {
  DateTime? first,
}) {
  final now = DateTime.now();
  final day = first != null && initial.isBefore(first)
      ? first
      : dayStart(initial);
  final defaultFirst = DateTime(now.year - datePickerYearsBack);
  final defaultLast = DateTime(now.year + datePickerYearsAhead);
  return showDatePicker(
    context: context,
    initialDate: day,
    firstDate: first ?? (day.isBefore(defaultFirst) ? day : defaultFirst),
    lastDate: day.isAfter(defaultLast) ? day : defaultLast,
  );
}
