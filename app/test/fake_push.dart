import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/device_repository.dart';
import 'package:che_gatto_guardi/push/device_notifications.dart';
import 'package:che_gatto_guardi/push/device_registration.dart';
import 'package:che_gatto_guardi/push/device_store.dart';
import 'package:che_gatto_guardi/push/push_action_handler.dart';
import 'package:che_gatto_guardi/push/push_message.dart';
import 'package:che_gatto_guardi/push/push_messaging.dart';
import 'package:che_gatto_guardi/ui/notifications/notifications_view_model.dart';

import 'fake_settings_repository.dart';

const pushToken = 'token-1';
const refreshedToken = 'token-2';
const deviceId = 'device-1';
const pushAppointmentId = '0199b000-1111-7000-8000-00000aaaaaaa';
const otherPushAppointmentId = '0199b000-1111-7000-8000-00000bbbbbbb';

const pushSettings = PushSettings(
  projectId: 'project',
  apiKey: 'key',
  senderId: 'sender',
  webAppId: 'web-app',
  webVapidKey: 'vapid',
  androidAppId: 'android-app',
);

const pushData = <String, Object?>{
  'kind': 'appointment_overdue',
  'appointment_id': pushAppointmentId,
  'title': 'Walk ended',
  'body': 'Rex, 10:00-11:00',
  'done_label': 'Done',
  'no_show_label': 'No-show',
  'done_message': 'Marked as done',
  'no_show_message': 'Marked as no-show',
  'changed_message': 'Already changed',
  'not_started_message': 'Not started yet',
  'failed_message': 'Saving not confirmed',
};

final pushMessage = PushMessage.fromData(pushData)!;
final otherPushMessage = PushMessage.fromData({
  ...pushData,
  'appointment_id': otherPushAppointmentId,
})!;

class FakeDeviceNotifications implements DeviceNotifications {
  @override
  bool supported = true;
  PushPermission current = PushPermission.undetermined;
  PushPermission answer = PushPermission.granted;
  int requests = 0;
  Completer<void>? pending;
  String? launchId;
  final openedController = StreamController<String>.broadcast();
  final changedController = StreamController<String>.broadcast();

  @override
  Future<PushPermission> permission() async {
    await pending?.future;
    return current;
  }

  @override
  Future<PushPermission> requestPermission() async {
    requests++;
    return current = answer;
  }

  @override
  Future<String?> launchAppointmentId() async => launchId;

  @override
  Stream<String> get opened => openedController.stream;

  @override
  Stream<String> get changed => changedController.stream;
}

class FakePushMessaging implements PushMessaging {
  bool failing = false;
  int registrations = 0;
  int unregistrations = 0;
  bool subscribed = true;
  Completer<void>? pending;
  final tokensController = StreamController<String>.broadcast();

  @override
  Stream<String> get tokens => tokensController.stream;

  @override
  Future<String> register(PushSettings settings) async {
    registrations++;
    await pending?.future;
    _check();
    if (!subscribed) {
      throw const PushNotSubscribedException('no subscription');
    }
    return pushToken;
  }

  @override
  Future<void> unregister(PushSettings settings) async {
    unregistrations++;
    _check();
  }

  void _check() {
    if (failing) {
      throw const PushException('unreachable');
    }
  }
}

class FakeDeviceRepository implements DeviceRepository {
  ApiFailure? failure;
  Object? unexpected;
  int attempts = 0;
  Completer<void>? pending;
  final registered = <(String, DevicePlatform, DeviceLocale)>[];
  final deleted = <String>[];

  @override
  Future<String> register({
    required String token,
    required DevicePlatform platform,
    required DeviceLocale locale,
  }) async {
    attempts++;
    _check();
    registered.add((token, platform, locale));
    await pending?.future;
    return deviceId;
  }

  @override
  Future<void> delete(String id) async {
    _check();
    deleted.add(id);
  }

  void _check() {
    if (unexpected != null) {
      throw unexpected!;
    }
    if (failure != null) {
      throw ApiException(failure!);
    }
  }
}

class FakeDeviceStore implements DeviceStore {
  String? stored;

  @override
  Future<String?> read() async => stored;

  @override
  Future<void> write(String deviceId) async => stored = deviceId;

  @override
  Future<void> clear() async => stored = null;
}

class FakePushDisplay implements PushDisplay {
  final shown = <PushMessage>[];
  final results = <String>[];
  final pending = <PushMessage>[];
  bool failing = false;

  @override
  Future<void> show(PushMessage message) async => shown.add(message);

  @override
  Future<void> showPending(PushMessage message) async {
    if (failing) {
      throw StateError('no notifications');
    }
    pending.add(message);
  }

  @override
  Future<void> showResult(PushMessage message, String result) async =>
      results.add(result);
}

class FakePush {
  FakePush({FakeSettingsRepository? settings})
    : settings = settings ?? FakeSettingsRepository();

  final FakeSettingsRepository settings;
  final notifications = FakeDeviceNotifications();
  final messaging = FakePushMessaging();
  final devices = FakeDeviceRepository();
  final store = FakeDeviceStore();
  DeviceLocale locale = DeviceLocale.it;

  late final registration = DeviceRegistration(
    messaging: messaging,
    devices: devices,
    store: store,
    platform: DevicePlatform.web,
    locale: () => locale,
  );
  late final viewModel = NotificationsViewModel(
    settings,
    notifications,
    registration,
  );
}
