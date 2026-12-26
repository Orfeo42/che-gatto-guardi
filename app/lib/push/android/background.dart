import 'dart:ui';

import 'package:cgg_api/generated/exports.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../config.dart';
import '../../data/appointment_repository.dart';
import '../../data/timed_dio.dart';
import '../../locale.dart';
import '../push_action_handler.dart';
import '../push_message.dart';
import 'handled_port.dart';
import 'local_push_display.dart';

const _settings = InitializationSettings(
  android: AndroidInitializationSettings('ic_notification'),
);

/// Prepares the notifications of the current isolate.
Future<LocalPushDisplay> initializeLocalNotifications(
  FlutterLocalNotificationsPlugin plugin, {
  void Function(NotificationResponse)? onTap,
}) async {
  await plugin.initialize(
    settings: _settings,
    onDidReceiveNotificationResponse: onTap,
    onDidReceiveBackgroundNotificationResponse: onNotificationAction,
  );
  final l10n = resolveLocalizations(PlatformDispatcher.instance.locales);
  return LocalPushDisplay(
    plugin,
    channelName: l10n.notificationsChannel,
    pendingText: l10n.notificationsSaving,
  );
}

/// Runs in a background isolate, also when the app is terminated.
@pragma('vm:entry-point')
Future<void> onBackgroundMessage(RemoteMessage remoteMessage) async {
  DartPluginRegistrant.ensureInitialized();
  final message = PushMessage.fromData(remoteMessage.data);
  if (message == null) {
    return;
  }
  final display = await initializeLocalNotifications(
    FlutterLocalNotificationsPlugin(),
  );
  await display.show(message);
}

/// All the buttons run in the same isolate, so this one sees every press.
final _actionHandler = PushActionHandler(
  ApiAppointmentRepository(AppointmentsClient(createTimedDio(apiBaseUrl))),
  () => initializeLocalNotifications(FlutterLocalNotificationsPlugin()),
  sendHandledAppointment,
);

/// Runs in a background isolate, also when the app is terminated.
@pragma('vm:entry-point')
Future<void> onNotificationAction(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  await _actionHandler.handle(response.actionId, response.payload);
}
