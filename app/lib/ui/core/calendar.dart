const int daysPerWeek = DateTime.daysPerWeek;

DateTime dayStart(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

DateTime weekStart(DateTime date) =>
    addDays(date, DateTime.monday - date.weekday);
