import 'package:cgg_api/generated/exports.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'android/android_notifications.dart';
import 'android/background.dart';
import 'android/handled_port.dart';
import 'device_notifications.dart';
import 'push_platform.dart';

Future<PushPlatform> createPushPlatform() async {
  if (defaultTargetPlatform != TargetPlatform.android) {
    return const PushPlatform(
      DevicePlatform.android,
      UnsupportedNotifications(),
    );
  }
  return PushPlatform(DevicePlatform.android, await _startNotifications());
}

/// The app must start also when the notifications do not.
Future<DeviceNotifications> _startNotifications() async {
  try {
    return await _startAndroidNotifications();
  } on Object catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'push notifications',
        context: ErrorDescription('while starting the notifications'),
      ),
    );
    return const UnsupportedNotifications();
  }
}

Future<DeviceNotifications> _startAndroidNotifications() async {
  final plugin = FlutterLocalNotificationsPlugin();
  final notifications = AndroidNotifications(
    permissions: PluginAndroidPermissions(plugin),
    launchDetails: plugin.getNotificationAppLaunchDetails,
    changed: listenToHandledAppointments(),
  );
  final display = await initializeLocalNotifications(
    plugin,
    onTap: notifications.onTap,
  );
  FirebaseMessaging.onBackgroundMessage(onBackgroundMessage);
  showForegroundMessages(
    FirebaseMessaging.onMessage.map((message) => message.data),
    display,
  );
  return notifications;
}
