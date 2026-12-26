import 'package:che_gatto_guardi/push/push_message.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_push.dart';

void main() {
  test('reads every field of a message', () {
    final message = PushMessage.fromData(pushData)!;

    expect(message.appointmentId, pushAppointmentId);
    expect(message.title, 'Walk ended');
    expect(message.body, 'Rex, 10:00-11:00');
    expect(message.doneLabel, 'Done');
    expect(message.noShowLabel, 'No-show');
    expect(message.doneMessage, 'Marked as done');
    expect(message.noShowMessage, 'Marked as no-show');
    expect(message.changedMessage, 'Already changed');
    expect(message.notStartedMessage, 'Not started yet');
    expect(message.failedMessage, 'Saving not confirmed');
  });

  test('accepts the reminder', () {
    final message = PushMessage.fromData({
      ...pushData,
      'kind': 'appointment_reminder',
    });

    expect(message, isNotNull);
  });

  test('ignores another kind', () {
    expect(PushMessage.fromData({...pushData, 'kind': 'other'}), isNull);
  });

  for (final id in [
    '',
    'appointment-1',
    '${pushAppointmentId}0',
    'x$pushAppointmentId',
    pushAppointmentId.replaceAll('a', 'g'),
  ]) {
    test('ignores a message with the appointment id "$id"', () {
      expect(PushMessage.fromData({...pushData, 'appointment_id': id}), isNull);
    });
  }

  for (final key in pushData.keys) {
    test('ignores a message without $key', () {
      expect(PushMessage.fromData({...pushData}..remove(key)), isNull);
    });
  }

  test('survives the notification payload', () {
    final message = PushMessage.decode(pushMessage.encode())!;

    expect(message.encode(), pushMessage.encode());
  });

  test('ignores a payload that is not a message', () {
    for (final payload in [null, '', 'text', '[]', '{}']) {
      expect(PushMessage.decode(payload), isNull);
    }
  });
}
