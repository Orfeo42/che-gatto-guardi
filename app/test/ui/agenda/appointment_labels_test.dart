import 'package:che_gatto_guardi/ui/agenda/appointment_labels.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _halfHour = 30;
const _eveningHour = 22;
const _toMidnight = Duration(hours: 2);

void main() {
  test('an end at midnight stays on the start day', () {
    final appointment = buildAppointment(
      startAt: DateTime(2026, 12, 23, _eveningHour),
      length: _toMidnight,
    );

    expect(spansDays(appointment), isFalse);
  });

  test('server times in UTC span days by the local calendar', () {
    final appointment = buildAppointment(
      startAt: DateTime(2026, 12, 24, 0, _halfHour).toUtc(),
    );

    expect(spansDays(appointment), isFalse);
  });
}
