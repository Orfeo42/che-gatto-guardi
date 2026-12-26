import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../push_action_handler.dart';
import '../push_message.dart';

const _channelId = 'appointments';
const _idDigits = 7;

/// The plugin tells the taps of two notifications apart only by their id, not
/// by their tag, and multiplies it by 16: more than 7 hex digits would not fit
/// in 32 bits. The last digits of our ids are random, the first ones are a
/// time.
int _notificationId(String appointmentId) => int.parse(
  appointmentId.substring(appointmentId.length - _idDigits),
  radix: 16,
);

class LocalPushDisplay implements PushDisplay {
  const LocalPushDisplay(
    this._plugin, {
    required this._channelName,
    required this._pendingText,
  });

  final FlutterLocalNotificationsPlugin _plugin;
  final String _channelName;
  final String _pendingText;

  @override
  Future<void> show(PushMessage message) => _show(message, message.body, [
    _button(PushAction.done, message.doneLabel),
    _button(PushAction.noShow, message.noShowLabel),
  ]);

  @override
  Future<void> showPending(PushMessage message) =>
      _show(message, _pendingText, const [], silent: true);

  @override
  Future<void> showResult(PushMessage message, String result) =>
      _show(message, result, const []);

  /// The notification stays until the result replaces it.
  AndroidNotificationAction _button(PushAction action, String label) =>
      AndroidNotificationAction(action.id, label, cancelNotification: false);

  Future<void> _show(
    PushMessage message,
    String body,
    List<AndroidNotificationAction> actions, {
    bool silent = false,
  }) => _plugin.show(
    id: _notificationId(message.appointmentId),
    title: message.title,
    body: body,
    payload: message.encode(),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        tag: message.appointmentId,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        styleInformation: BigTextStyleInformation(body),
        actions: actions,
        silent: silent,
      ),
    ),
  );
}
