import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/push/firebase_push_messaging.dart';
import 'package:che_gatto_guardi/push/push_messaging.dart';
import 'package:fake_async/fake_async.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_push.dart';

class _FakeGateway implements FirebaseGateway {
  final calls = <String>[];
  final _registered = StreamController<String>.broadcast();
  FirebaseOptions? options;
  String? vapidKey;
  String? workerPath;
  bool silent = false;
  Object? registerError;
  Object? unregisterError;

  @override
  Stream<String> get registered => _registered.stream;

  @override
  Future<void> initialize(FirebaseOptions options) async {
    calls.add('initialize');
    this.options = options;
  }

  @override
  Future<void> register({String? vapidKey, String? workerPath}) async {
    calls.add('register');
    this.vapidKey = vapidKey;
    this.workerPath = workerPath;
    if (registerError != null) {
      throw registerError!;
    }
    if (!silent) {
      _registered.add(pushToken);
    }
  }

  @override
  Future<void> unregister() async {
    calls.add('unregister');
    if (unregisterError != null) {
      throw unregisterError!;
    }
  }
}

class _FakeWorker implements PushWorker {
  _FakeWorker({required this.subscribed});

  final bool subscribed;

  @override
  String get path => 'worker.js';

  @override
  Future<bool> activate() async => subscribed;
}

void main() {
  late _FakeGateway gateway;

  setUp(() => gateway = _FakeGateway());

  test('Android registers with its own app id and no worker', () async {
    final messaging = FirebasePushMessaging(gateway, DevicePlatform.android);

    expect(await messaging.register(pushSettings), pushToken);

    expect(gateway.calls, ['initialize', 'register']);
    expect(gateway.options!.appId, pushSettings.androidAppId);
    expect(gateway.options!.projectId, pushSettings.projectId);
    expect(gateway.options!.apiKey, pushSettings.apiKey);
    expect(gateway.options!.messagingSenderId, pushSettings.senderId);
    expect(gateway.vapidKey, isNull);
    expect(gateway.workerPath, isNull);
  });

  test('the web registers with its worker and key', () async {
    final messaging = FirebasePushMessaging(
      gateway,
      DevicePlatform.web,
      worker: _FakeWorker(subscribed: true),
    );

    await messaging.register(pushSettings);

    expect(gateway.calls, ['initialize', 'register']);
    expect(gateway.options!.appId, pushSettings.webAppId);
    expect(gateway.vapidKey, pushSettings.webVapidKey);
    expect(gateway.workerPath, 'worker.js');
  });

  test('a browser without subscription starts from scratch', () async {
    gateway.unregisterError = StateError('not registered');
    final messaging = FirebasePushMessaging(
      gateway,
      DevicePlatform.web,
      worker: _FakeWorker(subscribed: false),
    );

    expect(await messaging.register(pushSettings), pushToken);

    expect(gateway.calls, ['initialize', 'unregister', 'register']);
  });

  test('plugin errors become PushException', () async {
    gateway
      ..registerError = StateError('blocked')
      ..unregisterError = StateError('offline');
    final messaging = FirebasePushMessaging(gateway, DevicePlatform.android);

    await expectLater(
      messaging.register(pushSettings),
      throwsA(isA<PushException>()),
    );
    await expectLater(
      messaging.unregister(pushSettings),
      throwsA(isA<PushException>()),
    );
  });

  test('a registration without answer fails after a while', () {
    fakeAsync((async) {
      gateway.silent = true;
      final messaging = FirebasePushMessaging(gateway, DevicePlatform.android);
      Object? error;
      messaging
          .register(pushSettings)
          .then<void>((_) {}, onError: (Object caught) => error = caught);

      async.elapse(registrationTimeout);

      expect(error, isA<PushException>());
    });
  });
}
