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
  _FakeWorker(
    this._gateway, {
    this.isSubscribed = true,
    this.subscribes = true,
  });

  final _FakeGateway _gateway;
  final bool isSubscribed;

  /// Whether registering creates the missing subscription.
  final bool subscribes;

  @override
  String get path => 'worker.js';

  @override
  Future<void> activate() async => _gateway.calls.add('activate');

  @override
  Future<bool> subscribed() async =>
      isSubscribed || subscribes && _gateway.calls.contains('register');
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
      worker: _FakeWorker(gateway),
    );

    await messaging.register(pushSettings);

    expect(gateway.calls, ['initialize', 'activate', 'register']);
    expect(gateway.options!.appId, pushSettings.webAppId);
    expect(gateway.vapidKey, pushSettings.webVapidKey);
    expect(gateway.workerPath, 'worker.js');
  });

  test('a browser without subscription starts from scratch', () async {
    gateway.unregisterError = StateError('not registered');
    final messaging = FirebasePushMessaging(
      gateway,
      DevicePlatform.web,
      worker: _FakeWorker(gateway, isSubscribed: false),
    );

    expect(await messaging.register(pushSettings), pushToken);

    expect(gateway.calls, ['initialize', 'activate', 'unregister', 'register']);
  });

  test('a browser left without subscription is not registered', () async {
    final messaging = FirebasePushMessaging(
      gateway,
      DevicePlatform.web,
      worker: _FakeWorker(gateway, isSubscribed: false, subscribes: false),
    );

    await expectLater(
      messaging.register(pushSettings),
      throwsA(isA<PushNotSubscribedException>()),
    );
    gateway.registerError = StateError('offline');
    await expectLater(
      messaging.register(pushSettings),
      throwsA(isA<PushNotSubscribedException>()),
    );
  });

  test('a failure with a subscription is not a missing one', () async {
    gateway.registerError = StateError('offline');
    final messaging = FirebasePushMessaging(
      gateway,
      DevicePlatform.web,
      worker: _FakeWorker(gateway),
    );

    await expectLater(
      messaging.register(pushSettings),
      throwsA(isNot(isA<PushNotSubscribedException>())),
    );
  });

  test('tokens can be listened to before registering', () async {
    final messaging = FirebasePushMessaging(gateway, DevicePlatform.android);
    final tokens = <String>[];
    messaging.tokens.listen(tokens.add);

    await messaging.register(pushSettings);
    await messaging.register(pushSettings);
    await pumpEventQueue();

    expect(tokens, [pushToken, pushToken]);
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
