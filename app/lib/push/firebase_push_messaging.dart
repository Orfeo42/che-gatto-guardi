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

  /// Installs the worker and waits until it is ready.
  Future<void> activate();

  /// Whether the browser has a push subscription for the worker.
  Future<bool> subscribed();
}

/// Registers through Firebase Cloud Messaging. The token is the Firebase
/// installation id, which replaces the deprecated registration tokens.
class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging(this._gateway, this._platform, {this._worker});

  final FirebaseGateway _gateway;
  final DevicePlatform _platform;
  final PushWorker? _worker;

  final _tokens = StreamController<String>.broadcast();
  StreamSubscription<String>? _registered;

  @override
  Stream<String> get tokens => _tokens.stream;

  @override
  Future<String> register(PushSettings settings) async {
    try {
      final token = await _register(settings).timeout(registrationTimeout);
      if (await _subscribed()) {
        return token;
      }
    } on Object catch (error) {
      throw await _subscribed()
          ? PushException(error)
          : PushNotSubscribedException(error);
    }
    throw const PushNotSubscribedException('registered without subscription');
  }

  @override
  Future<void> unregister(PushSettings settings) async {
    try {
      await _unregister(settings).timeout(registrationTimeout);
    } on Object catch (error) {
      throw PushException(error);
    }
  }

  Future<void> _unregister(PushSettings settings) async {
    await _initialize(settings);
    await _gateway.unregister();
  }

  Future<String> _register(PushSettings settings) async {
    await _initialize(settings);
    final worker = _worker;
    if (worker != null) {
      await worker.activate();
      if (!await worker.subscribed()) {
        await _forgetRegistration();
      }
    }
    final token = _tokens.stream.first;
    token.ignore();
    await _gateway.register(
      vapidKey: worker == null ? null : settings.webVapidKey,
      workerPath: worker?.path,
    );
    return token;
  }

  /// Firebase requires a listener before register() is called.
  Future<void> _initialize(PushSettings settings) async {
    await _gateway.initialize(_options(settings));
    _registered ??= _gateway.registered.listen(_tokens.add);
  }

  /// Only browsers have subscriptions.
  Future<bool> _subscribed() async {
    try {
      return await _worker?.subscribed() ?? true;
    } on Object {
      return false;
    }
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
}
