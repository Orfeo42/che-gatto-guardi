import '../destination.dart';

final String agendaPath = Destination.agenda.path;
final String newAppointmentPath = '$agendaPath/$newSegment';
const String newSegment = 'new';
const String editSegment = 'edit';
const String appointmentIdParameter = 'appointmentId';

String appointmentPath(String id) => '$agendaPath/$id';

String appointmentEditPath(String id) => '$agendaPath/$id/$editSegment';
