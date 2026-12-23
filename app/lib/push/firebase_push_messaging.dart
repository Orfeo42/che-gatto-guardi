import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'push_messaging.dart';

const registrationTimeout = Duration(seconds: 30);

/// The calls made to the Firebase plugins.
abstract class FirebaseGateway {
  Future<void> initialize(FirebaseOptions options);
  Future<void> register({String? vapidKey, String? workerPath});
  Future<void> unregister();
  Stream<String> get registered;
}

class PluginFirebaseGateway implements FirebaseGateway {
  const PluginFirebaseGateway();

  @override
  Future<void> initialize(FirebaseOptions options) async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: options);
    }
  }

  @override
  Future<void> register({String? vapidKey, String? workerPath}) =>
      FirebaseMessaging.instance.register(
        vapidKey: vapidKey,
        serviceWorkerScriptPath: workerPath,
      );

  @override
  Future<void> unregister() => FirebaseMessaging.instance.unregister();

  @override
  Stream<String> get registered => FirebaseMessaging.instance.onRegistered;
}

/// The service worker that receives the messages in a browser.
abstract class PushWorker {
  String get path;

  /// Installs the worker and tells whether it already has a subscription.
  Future<bool> activate();
}

/// Registers through Firebase Cloud Messaging. The token is the Firebase
/// installation id, which replaces the deprecated registration tokens.
class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging(this._gateway, this._platform, {this._worker});

  final FirebaseGateway _gateway;
  final DevicePlatform _platform;
  final PushWorker? _worker;

  @override
  Stream<String> get tokens => _gateway.registered;

  @override
  Future<String> register(PushSettings settings) =>
      _guard(() => _register(settings));

  @override
  Future<void> unregister(PushSettings settings) => _guard(() async {
    await _gateway.initialize(_options(settings));
    await _gateway.unregister();
  });

  Future<String> _register(PushSettings settings) async {
    await _gateway.initialize(_options(settings));
    final worker = _worker;
    if (worker != null && !await worker.activate()) {
      await _forgetRegistration();
    }
    // Firebase requires a listener before register() is called.
    final token = _gateway.registered.first;
    token.ignore();
    await _gateway.register(
      vapidKey: worker == null ? null : settings.webVapidKey,
      workerPath: worker?.path,
    );
    return token;
  }

  /// Firebase remembers a registration for days even after the browser dropped
  /// its subscription, and would not subscribe again.
  Future<void> _forgetRegistration() async {
    try {
      await _gateway.unregister();
    } on Object {
      // Nothing was registered.
    }
  }

  FirebaseOptions _options(PushSettings settings) => FirebaseOptions(
    apiKey: settings.apiKey,
    appId: switch (_platform) {
      DevicePlatform.web => settings.webAppId,
      DevicePlatform.android => settings.androidAppId,
    },
    messagingSenderId: settings.senderId,
    projectId: settings.projectId,
  );

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(registrationTimeout);
    } on Object catch (error) {
      throw PushException(error);
    }
  }
}
