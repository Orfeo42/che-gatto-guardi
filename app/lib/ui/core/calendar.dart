const int daysPerWeek = DateTime.daysPerWeek;

DateTime dayStart(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

DateTime weekStart(DateTime date) =>
    addDays(date, DateTime.monday - date.weekday);

int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

DateTime monthStart(DateTime date) => DateTime(date.year, date.month);

DateTime monthEnd(DateTime date) => DateTime(date.year, date.month + 1, 0);

DateTime addMonths(DateTime date, int months) =>
    DateTime(date.year, date.month + months);
