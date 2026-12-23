import 'dart:async';

import 'package:cgg_api/generated/exports.dart';

import '../data/api_exception.dart';
import '../data/device_repository.dart';
import 'device_store.dart';
import 'push_messaging.dart';

/// Keeps this device registered on the server while notifications are on.
class DeviceRegistration {
  DeviceRegistration({
    required this._messaging,
    required this._devices,
    required this._store,
    required this._platform,
    required this._locale,
  });

  final PushMessaging _messaging;
  final DeviceRepository _devices;
  final DeviceStore _store;
  final DevicePlatform _platform;
  final DeviceLocale Function() _locale;

  StreamSubscription<String>? _tokens;
  String? _token;
  Future<void>? _last;

  Future<bool> enabled() async => await _store.read() != null;

  /// Throws [PushException] or [ApiException] when the device is not
  /// registered.
  Future<void> enable(PushSettings settings) =>
      _serialize(() => _register(settings));

  /// Registers an enabled device again and tells whether messages can reach
  /// it.
  Future<bool> renew(PushSettings settings) => _serialize(() async {
    if (!await enabled()) {
      return false;
    }
    try {
      await _register(settings);
    } on PushNotSubscribedException {
      return false;
    } on PushException {
      // The registration made before is still valid.
    } on ApiException {
      // The registration made before is still valid.
    }
    return true;
  });

  /// Throws [ApiException] when the server still knows the device.
  Future<void> disable(PushSettings settings) => _serialize(() async {
    final deviceId = await _store.read();
    if (deviceId == null) {
      return;
    }
    await _delete(deviceId);
    await _store.clear();
    _token = null;
    try {
      await _messaging.unregister(settings);
    } on PushException {
      // The server no longer knows the device, so nothing reaches it anyway.
    }
  });

  /// Runs one change at a time, so that the last one requested wins.
  Future<T> _serialize<T>(Future<T> Function() change) {
    final result = _runAfter(_last, change);
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<T> _runAfter<T>(
    Future<void>? previous,
    Future<T> Function() change,
  ) async {
    if (previous != null) {
      await previous;
    }
    return change();
  }

  Future<void> _register(PushSettings settings) async {
    _tokens ??= _messaging.tokens.listen(
      (token) => unawaited(_serialize(() => _refresh(token))),
    );
    await _save(await _messaging.register(settings));
  }

  Future<void> _refresh(String token) async {
    if (token == _token || !await enabled()) {
      return;
    }
    try {
      await _save(token);
    } on ApiException {
      // The next start of the app registers the device again.
    }
  }

  Future<void> _save(String token) async {
    final deviceId = await _devices.register(
      token: token,
      platform: _platform,
      locale: _locale(),
    );
    await _store.write(deviceId);
    _token = token;
  }

  Future<void> _delete(String deviceId) async {
    try {
      await _devices.delete(deviceId);
    } on ApiException catch (error) {
      if (error.failure != ApiFailure.notFound) {
        rethrow;
      }
    }
  }
}
