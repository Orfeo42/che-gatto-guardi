import 'package:cgg_api/generated/exports.dart';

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
  PushActionHandler(this._appointments, this._openDisplay, this._onHandled);

  final AppointmentRepository _appointments;
  final Future<PushDisplay> Function() _openDisplay;
  final void Function(String appointmentId) _onHandled;

  /// The appointments with a button at work.
  final _running = <String>{};

  Future<void> handle(String? actionId, String? payload) async {
    final action = PushAction.byId(actionId);
    final message = PushMessage.decode(payload);
    if (action == null ||
        message == null ||
        !_running.add(message.appointmentId)) {
      return;
    }
    try {
      await _handle(action, message);
    } finally {
      _running.remove(message.appointmentId);
    }
  }

  Future<void> _handle(PushAction action, PushMessage message) async {
    final display = await _openDisplay();
    await display.showPending(message);
    final result = await _run(action, message);
    await display.showResult(message, result);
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
      return _failureText(error, message);
    }
  }

  String _failureText(ApiException error, PushMessage message) =>
      switch (error.code) {
        ProblemCode.appointmentNotScheduled => message.changedMessage,
        ProblemCode.appointmentNotStarted => message.notStartedMessage,
        _ => message.failedMessage,
      };
}
