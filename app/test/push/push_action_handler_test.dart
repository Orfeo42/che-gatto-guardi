import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/push/push_action_handler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_push.dart';
import '../fake_repositories.dart';

void main() {
  late FakeAppointmentRepository appointments;
  late FakePushDisplay display;
  late List<String> handled;
  late PushActionHandler handler;

  setUp(() {
    appointments = FakeAppointmentRepository()
      ..appointments = [
        buildAppointment(id: pushAppointmentId, startAt: DateTime(2026)),
      ];
    display = FakePushDisplay();
    handled = [];
    handler = PushActionHandler(appointments, display, handled.add);
  });

  test('done marks the appointment and says so', () async {
    await handler.handle('done', pushMessage.encode());

    expect(appointments.doneIds, [pushAppointmentId]);
    expect(appointments.noShowIds, isEmpty);
    expect(display.pending, [isNotNull]);
    expect(display.results, [pushMessage.doneMessage]);
    expect(handled, [pushAppointmentId]);
  });

  test('no-show marks the appointment and says so', () async {
    await handler.handle('no-show', pushMessage.encode());

    expect(appointments.noShowIds, [pushAppointmentId]);
    expect(appointments.doneIds, isEmpty);
    expect(display.results, [pushMessage.noShowMessage]);
  });

  test('a conflict says that the status was already changed', () async {
    appointments.failure = ApiFailure.conflict;

    await handler.handle('done', pushMessage.encode());

    expect(display.results, [pushMessage.changedMessage]);
  });

  for (final failure in [
    ApiFailure.network,
    ApiFailure.server,
    ApiFailure.notFound,
  ]) {
    test('a ${failure.name} failure says that nothing was saved', () async {
      appointments.failure = failure;

      await handler.handle('done', pushMessage.encode());

      expect(display.results, [pushMessage.failedMessage]);
    });
  }

  test('ignores an unknown button or payload', () async {
    await handler.handle('other', pushMessage.encode());
    await handler.handle(null, pushMessage.encode());
    await handler.handle('done', 'text');

    expect(appointments.doneIds, isEmpty);
    expect(display.results, isEmpty);
    expect(handled, isEmpty);
  });
}
