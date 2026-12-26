import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../device_notifications.dart';
import '../push_action_handler.dart';
import '../push_message.dart';

/// The Android permission calls, which the plugin only offers on its Android
/// implementation.
abstract class AndroidPermissions {
  Future<bool> granted();
  Future<bool> request();
}

class PluginAndroidPermissions implements AndroidPermissions {
  const PluginAndroidPermissions(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  @override
  Future<bool> granted() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> request() async =>
      await _android?.requestNotificationsPermission() ?? false;
}

class AndroidNotifications implements DeviceNotifications {
  AndroidNotifications({
    required this._permissions,
    required this._launchDetails,
    required this.changed,
  });

  final AndroidPermissions _permissions;
  final Future<NotificationAppLaunchDetails?> Function() _launchDetails;
  final _opened = StreamController<String>.broadcast();

  @override
  final Stream<String> changed;

  @override
  Stream<String> get opened => _opened.stream;

  @override
  bool get supported => true;

  /// Android does not tell a refusal from a question never asked.
  @override
  Future<PushPermission> permission() async => await _permissions.granted()
      ? PushPermission.granted
      : PushPermission.undetermined;

  @override
  Future<PushPermission> requestPermission() async =>
      await _permissions.request()
      ? PushPermission.granted
      : PushPermission.denied;

  @override
  Future<String?> launchAppointmentId() async {
    final details = await _launchDetails();
    if (details == null || !details.didNotificationLaunchApp) {
      return null;
    }
    return PushMessage.decode(details.notificationResponse?.payload)
        ?.appointmentId;
  }

  void onTap(NotificationResponse response) {
    final message = PushMessage.decode(response.payload);
    if (message != null) {
      _opened.add(message.appointmentId);
    }
  }
}

/// Android leaves showing the messages received in the foreground to the app.
StreamSubscription<Map<String, Object?>> showForegroundMessages(
  Stream<Map<String, Object?>> messages,
  PushDisplay display,
) => messages.listen((data) {
  final message = PushMessage.fromData(data);
  if (message != null) {
    unawaited(display.show(message));
  }
});
