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

String formatShortDay(String locale, DateTime day, {required DateTime today}) =>
    day.year == today.year
    ? DateFormat.MMMd(locale).format(day)
    : DateFormat.yMMMd(locale).format(day);

String formatMonthHeading(
  String locale,
  DateTime month, {
  required DateTime today,
}) {
  final format = month.year == today.year
      ? DateFormat.MMMM(locale)
      : DateFormat.yMMMM(locale);
  return toBeginningOfSentenceCase(format.format(month), locale);
}

String formatDateRange(String locale, DateTime first, DateTime last) =>
    '${formatDay(locale, first)}$rangeSeparator${formatDay(locale, last)}';

String formatMonthDay(String locale, DateTime day) =>
    DateFormat.MMMd(locale).format(day.toLocal());

String formatShortDayHeading(String locale, DateTime day) =>
    toBeginningOfSentenceCase(DateFormat.MMMEd(locale).format(day));

String formatFullDay(String locale, DateTime day) =>
    DateFormat.MMMMEEEEd(locale).format(day);

String formatMonth(String locale, DateTime month) =>
    DateFormat.yMMMM(locale).format(month);

String formatWeekday(String locale, DateTime day) =>
    DateFormat.E(locale).format(day);
