import 'dart:ui';

import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../config.dart';
import '../../data/appointment_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../locale.dart';
import '../push_action_handler.dart';
import '../push_message.dart';
import 'handled_port.dart';
import 'local_push_display.dart';

const _requestTimeout = Duration(seconds: 10);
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
  final l10n = lookupAppLocalizations(
    resolveLocale(PlatformDispatcher.instance.locales),
  );
  return LocalPushDisplay(plugin, l10n.notificationsChannel);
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

/// Runs in a background isolate, also when the app is terminated.
@pragma('vm:entry-point')
Future<void> onNotificationAction(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  final display = await initializeLocalNotifications(
    FlutterLocalNotificationsPlugin(),
  );
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: _requestTimeout,
      receiveTimeout: _requestTimeout,
    ),
  );
  final handler = PushActionHandler(
    ApiAppointmentRepository(AppointmentsClient(dio)),
    display,
    sendHandledAppointment,
  );
  await handler.handle(response.actionId, response.payload);
}
