import '../data/api_exception.dart';
import '../data/appointment_repository.dart';
import 'push_message.dart';

abstract class PushDisplay {
  Future<void> show(PushMessage message);

  /// Replaces the buttons of [message] while one of them is at work.
  Future<void> showPending(PushMessage message);

  /// Replaces the notification of [message] with [result], without buttons.
  Future<void> showResult(PushMessage message, String result);
}

/// Runs a notification button and shows how it went.
class PushActionHandler {
  const PushActionHandler(this._appointments, this._display, this._onHandled);

  final AppointmentRepository _appointments;
  final PushDisplay _display;
  final void Function(String appointmentId) _onHandled;

  Future<void> handle(String? actionId, String? payload) async {
    final action = PushAction.byId(actionId);
    final message = PushMessage.decode(payload);
    if (action == null || message == null) {
      return;
    }
    await _display.showPending(message);
    final result = await _run(action, message);
    await _display.showResult(message, result);
    _onHandled(message.appointmentId);
  }

  Future<String> _run(PushAction action, PushMessage message) async {
    try {
      switch (action) {
        case PushAction.done:
          await _appointments.done(message.appointmentId);
          return message.doneMessage;
        case PushAction.noShow:
          await _appointments.noShow(message.appointmentId);
          return message.noShowMessage;
      }
    } on ApiException catch (error) {
      return error.failure == ApiFailure.conflict
          ? message.changedMessage
          : message.failedMessage;
    }
  }
}
