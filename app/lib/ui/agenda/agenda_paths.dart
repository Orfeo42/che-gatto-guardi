import '../destination.dart';

final String agendaPath = Destination.agenda.path;
final String newAppointmentPath = '$agendaPath/$newSegment';
const String newSegment = 'new';
const String editSegment = 'edit';
const String dogPickerSegment = 'dogs';
const String appointmentIdParameter = 'appointmentId';
const String dateParameter = 'date';

String newAppointmentPathOn(DateTime day) => Uri(
  path: newAppointmentPath,
  queryParameters: {dateParameter: day.toIso8601String()},
).toString();

DateTime? initialDateOf(Uri uri) =>
    DateTime.tryParse(uri.queryParameters[dateParameter] ?? '');

String appointmentPath(String id) => '$agendaPath/$id';

String appointmentEditPath(String id) => '$agendaPath/$id/$editSegment';

String appointmentEditorPath(String? id) =>
    id == null ? newAppointmentPath : appointmentEditPath(id);

String dogPickerPath(String? appointmentId) =>
    '${appointmentEditorPath(appointmentId)}/$dogPickerSegment';
