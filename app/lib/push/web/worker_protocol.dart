import '../../ui/agenda/agenda_paths.dart';

const _workerFile = 'firebase-messaging-sw.js';
const _apiParameter = 'api';
const _agendaParameter = 'agenda';
const _savingParameter = 'saving';
const _typeKey = 'type';
const _appointmentIdKey = 'appointment_id';

enum WorkerEventType {
  opened('appointment_opened'),
  changed('appointment_changed');

  const WorkerEventType(this.id);

  final String id;
}

/// A message sent by the service worker to the open pages.
class WorkerEvent {
  const WorkerEvent(this.type, this.appointmentId);

  static WorkerEvent? parse(Object? data) {
    if (data is! Map<Object?, Object?>) {
      return null;
    }
    final type = WorkerEventType.values
        .where((type) => type.id == data[_typeKey])
        .firstOrNull;
    final appointmentId = data[_appointmentIdKey];
    if (type == null || appointmentId is! String) {
      return null;
    }
    return WorkerEvent(type, appointmentId);
  }

  final WorkerEventType type;
  final String appointmentId;
}

/// The worker is a static file, so its settings travel in the query of its
/// address, which the browser keeps while the app is closed.
String workerPath({
  required Uri page,
  required String apiBaseUrl,
  required String savingText,
}) => Uri(
  path: _workerFile,
  queryParameters: {
    _apiParameter: page.resolve(apiBaseUrl).toString(),
    _agendaParameter: page
        .resolve('.')
        .replace(fragment: agendaPath)
        .toString(),
    _savingParameter: savingText,
  },
).toString();
