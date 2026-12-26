import 'dart:async';

import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/push/device_notifications.dart';
import 'package:che_gatto_guardi/ui/notifications/notifications_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_push.dart';

void main() {
  late FakePush push;
  late NotificationsViewModel viewModel;

  setUp(() {
    push = FakePush();
    push.settings.pushSettings = pushSettings;
    viewModel = push.viewModel;
  });

  test('is hidden when the server has push off', () async {
    push.settings.pushSettings = null;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.hidden);
  });

  test('is hidden when the settings cannot be loaded', () async {
    push.settings.failing = true;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.hidden);
  });

  test('tells an unsupported browser', () async {
    push.notifications.supported = false;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.unsupported);
  });

  test('keeps the device registered while unsupported', () async {
    push.store.stored = deviceId;
    push.notifications.supported = false;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.unsupported);
    expect(push.store.stored, deviceId);
    expect(push.devices.deleted, isEmpty);
  });

  test('starts off without asking for the permission', () async {
    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.off);
    expect(push.notifications.requests, 0);
    expect(push.messaging.registrations, 0);
  });

  test('tells a permission denied before', () async {
    push.notifications.current = PushPermission.denied;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.denied);
  });

  test('tells a permission taken away while enabled', () async {
    push.store.stored = deviceId;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.denied);
    expect(push.notifications.requests, 0);
    expect(push.devices.deleted, [deviceId]);
    expect(push.store.stored, isNull);
  });

  test('keeps the device to remove when the server is unreachable', () async {
    push.store.stored = deviceId;
    push.devices.failure = ApiFailure.network;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.denied);
    expect(push.store.stored, deviceId);
  });

  test('registers again at start when already enabled', () async {
    push.store.stored = deviceId;
    push.notifications.current = PushPermission.granted;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.on);
    expect(push.devices.registered, hasLength(1));
    expect(push.notifications.requests, 0);
  });

  test('stays on when registering again fails', () async {
    push.store.stored = deviceId;
    push.notifications.current = PushPermission.granted;
    push.messaging.failing = true;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.on);
    expect(viewModel.failed, isFalse);
  });

  test('turning on asks for the permission and registers', () async {
    await viewModel.load();
    final busy = <bool>[];
    viewModel.addListener(() => busy.add(viewModel.busy));

    await viewModel.setEnabled(true);

    expect(viewModel.status, NotificationsStatus.on);
    expect(push.notifications.requests, 1);
    expect(push.devices.registered, hasLength(1));
    expect(busy, [true, false]);
  });

  test('a refused permission registers nothing and can be retried', () async {
    push.notifications.answer = PushPermission.denied;
    await viewModel.load();

    await viewModel.setEnabled(true);

    expect(viewModel.status, NotificationsStatus.denied);
    expect(push.messaging.registrations, 0);

    push.notifications.answer = PushPermission.granted;
    await viewModel.setEnabled(true);

    expect(viewModel.status, NotificationsStatus.on);
  });

  test('a failed registration stays off and tells it', () async {
    push.messaging.failing = true;
    await viewModel.load();

    await viewModel.setEnabled(true);

    expect(viewModel.status, NotificationsStatus.off);
    expect(viewModel.failed, isTrue);
    expect(viewModel.busy, isFalse);
  });

  test('turning off removes the device', () async {
    await viewModel.load();
    await viewModel.setEnabled(true);

    await viewModel.setEnabled(false);

    expect(viewModel.status, NotificationsStatus.off);
    expect(push.devices.deleted, [deviceId]);
  });

  test('stays on when the device cannot be removed', () async {
    await viewModel.load();
    await viewModel.setEnabled(true);
    push.devices.failure = ApiFailure.network;

    await viewModel.setEnabled(false);

    expect(viewModel.status, NotificationsStatus.on);
    expect(viewModel.failed, isTrue);
  });

  test('tells when the browser lost its subscription', () async {
    push.store.stored = deviceId;
    push.notifications.current = PushPermission.granted;
    push.messaging.subscribed = false;

    await viewModel.load();

    expect(viewModel.status, NotificationsStatus.off);
    expect(viewModel.failed, isTrue);
  });

  test('turning off during the renewal at start wins', () async {
    push.store.stored = deviceId;
    push.notifications.current = PushPermission.granted;
    push.messaging.pending = Completer();
    final loading = viewModel.load();
    await pumpEventQueue();

    final change = viewModel.setEnabled(false);
    push.messaging.pending!.complete();
    await Future.wait([loading, change]);

    expect(viewModel.status, NotificationsStatus.off);
    expect(viewModel.failed, isFalse);
    expect(push.store.stored, isNull);
  });

  test('a lost subscription is not told after turning off', () async {
    push.store.stored = deviceId;
    push.notifications.current = PushPermission.granted;
    push.messaging
      ..subscribed = false
      ..pending = Completer();
    final loading = viewModel.load();
    await pumpEventQueue();

    final change = viewModel.setEnabled(false);
    push.messaging.pending!.complete();
    await Future.wait([loading, change]);

    expect(viewModel.status, NotificationsStatus.off);
    expect(viewModel.failed, isFalse);
  });

  test('loading again does not undo a choice made meanwhile', () async {
    await viewModel.load();
    await viewModel.setEnabled(true);

    push.notifications.pending = Completer();
    final loading = viewModel.load();
    await pumpEventQueue();
    await viewModel.setEnabled(false);
    push.notifications.pending!.complete();
    await loading;

    expect(viewModel.status, NotificationsStatus.off);
    expect(viewModel.failed, isFalse);
  });

  test('loading while a change is at work keeps its result', () async {
    await viewModel.load();
    push.messaging.pending = Completer();
    final change = viewModel.setEnabled(true);
    await pumpEventQueue();

    push.notifications.pending = Completer();
    final loading = viewModel.load();
    await pumpEventQueue();
    push.messaging.pending!.complete();
    await change;
    push.notifications.pending!.complete();
    await loading;

    expect(viewModel.status, NotificationsStatus.on);
  });

  test('ignores a second change while one is at work', () async {
    await viewModel.load();

    await Future.wait([viewModel.setEnabled(true), viewModel.setEnabled(true)]);

    expect(push.notifications.requests, 1);
    expect(push.messaging.registrations, 1);
  });

  test('an unexpected error does not leave the switch stuck', () async {
    push.devices.unexpected = StateError('unexpected');
    await viewModel.load();

    await viewModel.setEnabled(true);

    expect(viewModel.busy, isFalse);
    expect(viewModel.failed, isTrue);
    expect(viewModel.status, NotificationsStatus.off);
  });

  test('a permission granted later is not shown as denied', () async {
    push.notifications.current = PushPermission.denied;
    push.messaging.failing = true;
    await viewModel.load();

    await viewModel.setEnabled(true);

    expect(viewModel.status, NotificationsStatus.off);
    expect(viewModel.failed, isTrue);
  });
}
