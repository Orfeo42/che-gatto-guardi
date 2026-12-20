import 'package:intl/intl.dart';

const String rangeSeparator = '–';

String formatTimeRange(String locale, DateTime start, DateTime end) {
  final format = DateFormat.Hm(locale);
  return '${format.format(start.toLocal())}$rangeSeparator'
      '${format.format(end.toLocal())}';
}

String formatTime(String locale, DateTime time) =>
    DateFormat.Hm(locale).format(time.toLocal());

String formatDayHeading(String locale, DateTime day) =>
    DateFormat.yMMMEd(locale).format(day);

String formatDay(String locale, DateTime day) =>
    DateFormat.yMd(locale).format(day);

String formatDateRange(String locale, DateTime first, DateTime last) =>
    '${formatDay(locale, first)}$rangeSeparator${formatDay(locale, last)}';
