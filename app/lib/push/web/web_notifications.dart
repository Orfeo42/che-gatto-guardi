import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../device_notifications.dart';
import '../firebase_push_messaging.dart';
import 'worker_protocol.dart';

class WebNotifications implements DeviceNotifications {
  WebNotifications() {
    if (web.window.navigator.has('serviceWorker')) {
      web.window.navigator.serviceWorker.onmessage = _onMessage.toJS;
    }
  }

  final _events = StreamController<WorkerEvent>.broadcast();

  @override
  bool get supported =>
      web.window.isSecureContext &&
      web.window.navigator.has('serviceWorker') &&
      web.window.has('PushManager') &&
      web.window.has('Notification');

  @override
  Future<PushPermission> permission() async =>
      _toPermission(web.Notification.permission);

  @override
  Future<PushPermission> requestPermission() async =>
      _toPermission((await web.Notification.requestPermission().toDart).toDart);

  /// The worker opens the page of the appointment by its address.
  @override
  Future<String?> launchAppointmentId() async => null;

  @override
  Stream<String> get opened => _appointments(WorkerEventType.opened);

  @override
  Stream<String> get changed => _appointments(WorkerEventType.changed);

  Stream<String> _appointments(WorkerEventType type) => _events.stream
      .where((event) => event.type == type)
      .map((event) => event.appointmentId);

  void _onMessage(web.MessageEvent message) {
    final event = WorkerEvent.parse(message.data.dartify());
    if (event != null) {
      _events.add(event);
    }
  }

  PushPermission _toPermission(String permission) => switch (permission) {
    'granted' => PushPermission.granted,
    'denied' => PushPermission.denied,
    _ => PushPermission.undetermined,
  };
}

class WebPushWorker implements PushWorker {
  const WebPushWorker(this.path);

  @override
  final String path;

  @override
  Future<void> activate() async {
    final container = web.window.navigator.serviceWorker;
    await container.register(path.toJS).toDart;
    await container.ready.toDart;
  }

  @override
  Future<bool> subscribed() async {
    final registration = await web.window.navigator.serviceWorker
        .getRegistration()
        .toDart;
    final subscription = await registration?.pushManager
        .getSubscription()
        .toDart;
    return subscription != null;
  }
}
