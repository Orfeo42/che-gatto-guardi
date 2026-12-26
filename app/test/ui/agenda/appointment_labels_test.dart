import 'package:che_gatto_guardi/ui/agenda/appointment_labels.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_repositories.dart';

const _halfHour = 30;

void main() {
  test('server times in UTC span days by the local calendar', () {
    final appointment = buildAppointment(
      startAt: DateTime(2026, 12, 24, 0, _halfHour).toUtc(),
    );

    expect(spansDays(appointment), isFalse);
  });
}
