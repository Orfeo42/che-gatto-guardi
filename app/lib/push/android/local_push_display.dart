import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../push_action_handler.dart';
import '../push_message.dart';

const _channelId = 'appointments';
// Notifications are told apart by their tag, the appointment id.
const _notificationId = 0;
// Longer than the timeouts of a request, in case its isolate is stopped.
const _pendingTimeoutMs = 30000;

class LocalPushDisplay implements PushDisplay {
  const LocalPushDisplay(this._plugin, this._channelName);

  final FlutterLocalNotificationsPlugin _plugin;
  final String _channelName;

  @override
  Future<void> show(PushMessage message) => _show(message, message.body, [
    AndroidNotificationAction(PushAction.done.id, message.doneLabel),
    AndroidNotificationAction(PushAction.noShow.id, message.noShowLabel),
  ]);

  @override
  Future<void> showPending(PushMessage message) =>
      _show(message, message.body, const [], pending: true);

  @override
  Future<void> showResult(PushMessage message, String result) =>
      _show(message, result, const []);

  Future<void> _show(
    PushMessage message,
    String body,
    List<AndroidNotificationAction> actions, {
    bool pending = false,
  }) => _plugin.show(
    id: _notificationId,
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
        silent: pending,
        showProgress: pending,
        indeterminate: pending,
        timeoutAfter: pending ? _pendingTimeoutMs : null,
      ),
    ),
  );
}
