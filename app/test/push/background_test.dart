import 'dart:ui';

import 'package:che_gatto_guardi/locale.dart';
import 'package:che_gatto_guardi/push/android/background.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_push.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

NotificationResponse _press(String actionId) => NotificationResponse(
  notificationResponseType: NotificationResponseType.selectedNotificationAction,
  actionId: actionId,
  payload: pushMessage.encode(),
);

Map<Object?, Object?> _details(Map<Object?, Object?> shown) =>
    shown['platformSpecifics']! as Map<Object?, Object?>;

void main() {
  test('two presses at once run once, with the localized texts', () async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final shown = <Map<Object?, Object?>>[];
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method == 'show') {
        shown.add(call.arguments as Map<Object?, Object?>);
      }
      return call.method == 'initialize' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

    // No request leaves the test: its binding answers 400 to all of them.
    await Future.wait([
      onNotificationAction(_press('done')),
      onNotificationAction(_press('no-show')),
    ]);

    final l10n = resolveLocalizations(PlatformDispatcher.instance.locales);
    expect(shown.map((arguments) => arguments['body']), [
      l10n.notificationsSaving,
      pushMessage.failedMessage,
    ]);
    expect(
      shown.map((arguments) => _details(arguments)['channelName']),
      everyElement(l10n.notificationsChannel),
    );
  });
}
