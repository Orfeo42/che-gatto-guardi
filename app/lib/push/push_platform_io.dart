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
  return PushPlatform(DevicePlatform.android, notifications);
}
