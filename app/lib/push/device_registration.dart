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

  Future<bool> enabled() async => await _store.read() != null;

  /// Throws [PushException] or [ApiException] when the device is not
  /// registered.
  Future<void> enable(PushSettings settings) async {
    await _save(await _messaging.register(settings));
    _listen();
  }

  /// Throws [ApiException] when the server still knows the device.
  Future<void> disable(PushSettings settings) async {
    final deviceId = await _store.read();
    if (deviceId == null) {
      return;
    }
    _tokens?.pause();
    try {
      await _delete(deviceId);
    } on ApiException {
      _tokens?.resume();
      rethrow;
    }
    _stopListening();
    await _store.clear();
    _token = null;
    try {
      await _messaging.unregister(settings);
    } on PushException {
      // The server no longer knows the device, so nothing reaches it anyway.
    }
  }

  void _stopListening() {
    unawaited(_tokens?.cancel());
    _tokens = null;
  }

  void _listen() {
    _stopListening();
    _tokens = _messaging.tokens.listen((token) => unawaited(_refresh(token)));
  }

  Future<void> _refresh(String token) async {
    if (token == _token) {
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
