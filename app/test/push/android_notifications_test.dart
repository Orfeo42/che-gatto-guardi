import 'dart:async';

import 'package:che_gatto_guardi/push/android/android_notifications.dart';
import 'package:che_gatto_guardi/push/android/handled_port.dart';
import 'package:che_gatto_guardi/push/android/local_push_display.dart';
import 'package:che_gatto_guardi/push/device_notifications.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_push.dart';

const _savingText = 'Saving';

class _FakePermissions implements AndroidPermissions {
  bool isGranted = false;
  bool answer = true;

  @override
  Future<bool> granted() async => isGranted;

  @override
  Future<bool> request() async => isGranted = answer;
}

class _FakePlugin extends Fake implements FlutterLocalNotificationsPlugin {
  final shown = <({int id, String? body, String? payload})>[];
  final details = <AndroidNotificationDetails>[];

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shown.add((id: id, body: body, payload: payload));
    details.add(notificationDetails!.android!);
  }
}

LocalPushDisplay _display(_FakePlugin plugin) => LocalPushDisplay(
  plugin,
  channelName: 'Appointments',
  pendingText: _savingText,
);

NotificationResponse _tap(String? payload) => NotificationResponse(
  notificationResponseType: NotificationResponseType.selectedNotification,
  payload: payload,
);

void main() {
  late _FakePermissions permissions;
  NotificationAppLaunchDetails? launch;
  late AndroidNotifications notifications;

  setUp(() {
    permissions = _FakePermissions();
    launch = null;
    notifications = AndroidNotifications(
      permissions: permissions,
      launchDetails: () async => launch,
      changed: const Stream.empty(),
    );
  });

  test('asks for the permission', () async {
    expect(await notifications.permission(), PushPermission.undetermined);
    expect(await notifications.requestPermission(), PushPermission.granted);
    expect(await notifications.permission(), PushPermission.granted);
  });

  test('reports a refused permission', () async {
    permissions.answer = false;

    expect(await notifications.requestPermission(), PushPermission.denied);
  });

  test('a tap opens the appointment', () async {
    final opened = <String>[];
    notifications.opened.listen(opened.add);

    notifications
      ..onTap(_tap(pushMessage.encode()))
      ..onTap(_tap('text'));
    await pumpEventQueue();

    expect(opened, [pushAppointmentId]);
  });

  test('knows the notification that started the app', () async {
    launch = NotificationAppLaunchDetails(
      true,
      notificationResponse: _tap(pushMessage.encode()),
    );

    expect(await notifications.launchAppointmentId(), pushAppointmentId);
  });

  test('knows when the app was started by its icon', () async {
    expect(await notifications.launchAppointmentId(), isNull);

    launch = const NotificationAppLaunchDetails(false);

    expect(await notifications.launchAppointmentId(), isNull);
  });

  test('shows the messages received in the foreground', () async {
    final messages = StreamController<Map<String, Object?>>();
    final display = FakePushDisplay();
    showForegroundMessages(messages.stream, display);

    messages
      ..add(pushData)
      ..add({'kind': 'other'});
    await pumpEventQueue();

    expect(display.shown.single.appointmentId, pushAppointmentId);
  });

  test('the notification has the two buttons', () async {
    final plugin = _FakePlugin();

    await _display(plugin).show(pushMessage);

    final details = plugin.details.single;
    expect(plugin.shown.single.body, pushMessage.body);
    expect(plugin.shown.single.payload, pushMessage.encode());
    expect(details.tag, pushAppointmentId);
    expect(details.actions!.map((action) => (action.id, action.title)), [
      ('done', pushMessage.doneLabel),
      ('no-show', pushMessage.noShowLabel),
    ]);
  });

  test('a button does not remove the notification', () async {
    final plugin = _FakePlugin();

    await _display(plugin).show(pushMessage);

    final actions = plugin.details.single.actions!;
    expect(actions.map((action) => action.cancelNotification), [false, false]);
  });

  test('two appointments never share a notification', () async {
    final plugin = _FakePlugin();

    // Another display, as in the background isolate.
    await _display(plugin).show(pushMessage);
    await _display(plugin).show(otherPushMessage);
    await _display(plugin).showPending(pushMessage);
    await _display(plugin).showResult(otherPushMessage, 'Result');

    expect(plugin.shown.map((shown) => shown.id), [
      0xaaaaaaa,
      0xbbbbbbb,
      0xaaaaaaa,
      0xbbbbbbb,
    ]);
    expect(plugin.details.map((details) => details.tag), [
      pushAppointmentId,
      otherPushAppointmentId,
      pushAppointmentId,
      otherPushAppointmentId,
    ]);
  });

  test('the result replaces the notification, without buttons', () async {
    final plugin = _FakePlugin();
    final display = _display(plugin);

    await display.show(pushMessage);
    await display.showResult(pushMessage, pushMessage.doneMessage);

    expect(plugin.shown.last.body, pushMessage.doneMessage);
    expect(plugin.shown.last.id, plugin.shown.first.id);
    expect(plugin.details.last.tag, plugin.details.first.tag);
    expect(plugin.details.last.actions, isEmpty);
  });

  test('meanwhile the notification says that it is saving', () async {
    final plugin = _FakePlugin();

    await _display(plugin).showPending(pushMessage);

    final details = plugin.details.single;
    expect(plugin.shown.single.body, _savingText);
    expect(plugin.shown.single.payload, pushMessage.encode());
    expect(details.actions, isEmpty);
    expect(details.silent, isTrue);
    expect(details.tag, pushAppointmentId);
  });

  test('the notification stays when its isolate is stopped', () async {
    final plugin = _FakePlugin();

    await _display(plugin).showPending(pushMessage);

    final details = plugin.details.single;
    expect(details.timeoutAfter, isNull);
    expect(details.showProgress, isFalse);
    expect(details.ongoing, isFalse);
  });

  test('the running app hears about a handled appointment', () async {
    final handled = listenToHandledAppointments().first;

    sendHandledAppointment(pushAppointmentId);

    expect(await handled, pushAppointmentId);
  });
}
