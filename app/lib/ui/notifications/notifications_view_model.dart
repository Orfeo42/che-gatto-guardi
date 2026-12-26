import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/settings_repository.dart';
import '../../push/device_notifications.dart';
import '../../push/device_registration.dart';
import '../core/safe_change_notifier.dart';

enum NotificationsStatus {
  /// Not known yet, or the server does not send notifications.
  hidden,
  unsupported,
  denied,
  off,
  on,
}

class NotificationsViewModel extends ChangeNotifier with SafeChangeNotifier {
  NotificationsViewModel(this._settings, this._device, this._registration);

  final SettingsRepository _settings;
  final DeviceNotifications _device;
  final DeviceRegistration _registration;

  PushSettings? _push;
  NotificationsStatus _status = NotificationsStatus.hidden;
  bool _busy = false;
  bool _failed = false;
  int _choices = 0;

  NotificationsStatus get status => _status;
  bool get busy => _busy;

  /// Whether the last change failed.
  bool get failed => _failed;

  Future<void> load() async {
    if (_busy) {
      return;
    }
    final choices = _choices;
    final push = await _loadSettings();
    final enabled = push != null && await _registration.enabled();
    final status = push == null
        ? NotificationsStatus.hidden
        : await _currentStatus(enabled);
    if (choices != _choices) {
      return;
    }
    _push = push;
    _status = status;
    notifyListeners();
    if (push == null || !enabled) {
      return;
    }
    if (status == NotificationsStatus.on) {
      await _renew(push);
    } else if (status == NotificationsStatus.denied) {
      await _forget(push);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    final push = _push;
    if (push == null || _busy) {
      return;
    }
    _choices++;
    _busy = true;
    _failed = false;
    notifyListeners();
    try {
      await (enabled ? _enable(push) : _disable(push));
    } on Object {
      _failed = true;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<PushSettings?> _loadSettings() async {
    try {
      return await _settings.push();
    } on ApiException {
      return null;
    }
  }

  Future<NotificationsStatus> _currentStatus(bool enabled) async {
    if (!_device.supported) {
      return NotificationsStatus.unsupported;
    }
    return switch (await _device.permission()) {
      PushPermission.denied => NotificationsStatus.denied,
      PushPermission.undetermined =>
        enabled ? NotificationsStatus.denied : NotificationsStatus.off,
      PushPermission.granted =>
        enabled ? NotificationsStatus.on : NotificationsStatus.off,
    };
  }

  Future<void> _enable(PushSettings push) async {
    if (await _device.requestPermission() != PushPermission.granted) {
      _status = NotificationsStatus.denied;
      return;
    }
    if (_status == NotificationsStatus.denied) {
      _status = NotificationsStatus.off;
    }
    await _registration.enable(push);
    _status = NotificationsStatus.on;
  }

  Future<void> _disable(PushSettings push) async {
    await _registration.disable(push);
    _status = NotificationsStatus.off;
  }

  Future<void> _renew(PushSettings push) async {
    final choices = _choices;
    final reachable = await _registration.renew(push);
    if (reachable || choices != _choices) {
      return;
    }
    _status = NotificationsStatus.off;
    _failed = true;
    notifyListeners();
  }

  /// The user took the permission away in the settings of the device.
  Future<void> _forget(PushSettings push) async {
    try {
      await _registration.disable(push);
    } on ApiException {
      // The next start of the app tries again.
    }
  }
}
