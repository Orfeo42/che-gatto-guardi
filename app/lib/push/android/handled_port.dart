import 'dart:isolate';
import 'dart:ui';

const _portName = 'handled_appointments';

/// Carries the ids of the appointments changed by a notification button from
/// the background isolate to the running app.
Stream<String> listenToHandledAppointments() {
  final port = ReceivePort();
  IsolateNameServer.removePortNameMapping(_portName);
  IsolateNameServer.registerPortWithName(port.sendPort, _portName);
  return port
      .where((message) => message is String)
      .cast<String>()
      .asBroadcastStream();
}

void sendHandledAppointment(String appointmentId) =>
    IsolateNameServer.lookupPortByName(_portName)?.send(appointmentId);
