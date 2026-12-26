import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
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
        for (final id in [pushAppointmentId, otherPushAppointmentId])
          buildAppointment(id: id, startAt: DateTime(2026)),
      ];
    display = FakePushDisplay();
    handled = [];
    handler = PushActionHandler(appointments, () async => display, handled.add);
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

  test('a refusal says why', () async {
    appointments.failure = ApiFailure.conflict;

    for (final (code, text) in [
      (ProblemCode.appointmentNotScheduled, pushMessage.changedMessage),
      (ProblemCode.appointmentNotStarted, pushMessage.notStartedMessage),
      (ProblemCode.appointmentInvoiced, pushMessage.failedMessage),
      (null, pushMessage.failedMessage),
    ]) {
      appointments.failureCode = code;
      await handler.handle('done', pushMessage.encode());

      expect(display.results.last, text, reason: '$code');
    }
  });

  for (final failure in [
    ApiFailure.network,
    ApiFailure.server,
    ApiFailure.notFound,
  ]) {
    test(
      'a ${failure.name} failure says that saving is not confirmed',
      () async {
        appointments.failure = failure;

        await handler.handle('done', pushMessage.encode());

        expect(display.results, [pushMessage.failedMessage]);
      },
    );
  }

  group('while a button is at work', () {
    late Completer<void> gate;

    setUp(() => appointments.doneGate = gate = Completer<void>());

    test('a second press for the same appointment is ignored', () async {
      final first = handler.handle('done', pushMessage.encode());
      final second = handler.handle('no-show', pushMessage.encode());
      gate.complete();
      await Future.wait([first, second]);

      expect(appointments.doneIds, [pushAppointmentId]);
      expect(appointments.noShowIds, isEmpty);
      expect(display.pending, hasLength(1));
      expect(display.results, [pushMessage.doneMessage]);
    });

    test('another appointment can be marked', () async {
      final first = handler.handle('done', pushMessage.encode());
      final second = handler.handle('done', otherPushMessage.encode());
      gate.complete();
      await Future.wait([first, second]);

      expect(appointments.doneIds, [pushAppointmentId, otherPushAppointmentId]);
    });
  });

  test('a press after a failure tries again', () async {
    appointments.failure = ApiFailure.network;
    await handler.handle('done', pushMessage.encode());
    appointments.failure = null;
    await handler.handle('done', pushMessage.encode());

    expect(display.results, [
      pushMessage.failedMessage,
      pushMessage.doneMessage,
    ]);
  });

  test('a press after an unexpected error tries again', () async {
    display.failing = true;
    await expectLater(
      handler.handle('done', pushMessage.encode()),
      throwsStateError,
    );
    display.failing = false;
    await handler.handle('done', pushMessage.encode());

    expect(appointments.doneIds, [pushAppointmentId]);
    expect(display.results, [pushMessage.doneMessage]);
  });

  test('ignores an unknown button or payload', () async {
    await handler.handle('other', pushMessage.encode());
    await handler.handle(null, pushMessage.encode());
    await handler.handle('done', 'text');

    expect(appointments.doneIds, isEmpty);
    expect(display.results, isEmpty);
    expect(handled, isEmpty);
  });
}
