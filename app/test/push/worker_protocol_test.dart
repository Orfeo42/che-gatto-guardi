import 'package:che_gatto_guardi/l10n/app_localizations.dart';
import 'package:che_gatto_guardi/locale.dart';
import 'package:che_gatto_guardi/push/web/worker_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the worker path carries absolute addresses', () {
    final path = Uri.parse(
      workerPath(
        page: Uri.parse('https://gatto.example/#/customers/1'),
        apiBaseUrl: '/api/v1',
        savingText: 'Saving… & wait',
      ),
    );

    expect(path.path, 'firebase-messaging-sw.js');
    expect(path.queryParameters, {
      'api': 'https://gatto.example/api/v1',
      'agenda': 'https://gatto.example/#/agenda',
      'saving': 'Saving… & wait',
    });
  });

  test('the worker path keeps an API on another host', () {
    final path = Uri.parse(
      workerPath(
        page: Uri.parse('http://localhost:8090/'),
        apiBaseUrl: 'http://localhost:8080/api/v1',
        savingText: 'Saving…',
      ),
    );

    expect(path.queryParameters['api'], 'http://localhost:8080/api/v1');
  });

  for (final locale in appLocales) {
    test('the worker saves with the text of the $locale language', () {
      final path = Uri.parse(
        localizedWorkerPath(
          page: Uri.parse('https://gatto.example/'),
          apiBaseUrl: '/api/v1',
          locales: [locale],
        ),
      );

      expect(
        path.queryParameters['saving'],
        lookupAppLocalizations(locale).notificationsSaving,
      );
    });
  }

  test('reads the messages of the worker', () {
    final opened = WorkerEvent.parse({
      'type': 'appointment_opened',
      'appointment_id': 'appointment-1',
    })!;
    final changed = WorkerEvent.parse({
      'type': 'appointment_changed',
      'appointment_id': 'appointment-1',
    })!;

    expect(opened.type, WorkerEventType.opened);
    expect(opened.appointmentId, 'appointment-1');
    expect(changed.type, WorkerEventType.changed);
  });

  test('ignores the messages of others', () {
    for (final data in [
      null,
      'text',
      <String, Object?>{},
      {'type': 'other', 'appointment_id': 'appointment-1'},
      {'type': 'appointment_opened'},
    ]) {
      expect(WorkerEvent.parse(data), isNull);
    }
  });
}
