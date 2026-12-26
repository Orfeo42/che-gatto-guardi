import 'package:che_gatto_guardi/ui/core/calendar.dart';
import 'package:flutter_test/flutter_test.dart';

const _lateHour = 23;
const _earlyHour = 1;
const _daysAcrossChange = 2;
const _monthLength = 31;

void main() {
  test('dayStart drops the time of day', () {
    expect(dayStart(DateTime(2027, 3, 28, _lateHour)), DateTime(2027, 3, 28));
  });

  test('addDays moves by calendar days across a month end', () {
    expect(addDays(DateTime(2027, 3, _monthLength), 1), DateTime(2027, 4, 1));
    expect(addDays(DateTime(2027, 3, 1), -1), DateTime(2027, 2, 28));
  });

  test('calendarDaysBetween counts calendar days around a clock change', () {
    final before = DateTime(2027, 3, 27, _lateHour);
    final after = DateTime(2027, 3, 29, _earlyHour);

    expect(calendarDaysBetween(before, after), _daysAcrossChange);
    expect(calendarDaysBetween(after, before), -_daysAcrossChange);
    expect(calendarDaysBetween(before, before), 0);
  });

  test('calendarDaysBetween ignores the time of day', () {
    expect(
      calendarDaysBetween(
        DateTime(2027, 3, 27, _lateHour),
        DateTime(2027, 3, 28, _earlyHour),
      ),
      1,
    );
  });

  test('monthStart and monthEnd bound the month', () {
    expect(monthStart(DateTime(2026, 11, 17, _lateHour)), DateTime(2026, 11));
    expect(monthEnd(DateTime(2026, 11, 17)), DateTime(2026, 11, 30));
    expect(monthEnd(DateTime(2026, 12, 1)), DateTime(2026, 12, 31));
    expect(monthEnd(DateTime(2028, 2, 10)), DateTime(2028, 2, 29));
  });

  test('addMonths moves to the first of the month across years', () {
    expect(addMonths(DateTime(2026, 12, 20), 1), DateTime(2027));
    expect(addMonths(DateTime(2027, 1, 31), -1), DateTime(2026, 12));
    expect(addMonths(DateTime(2026, 3, 31), -1), DateTime(2026, 2));
  });
}
