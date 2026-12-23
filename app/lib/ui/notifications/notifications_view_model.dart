import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/settings_repository.dart';
import '../../push/device_notifications.dart';
import '../../push/device_registration.dart';
import '../../push/push_messaging.dart';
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

  NotificationsStatus get status => _status;
  bool get busy => _busy;

  /// Whether the last change requested by the user failed.
  bool get failed => _failed;

  Future<void> load() async {
    try {
      _push = await _settings.push();
    } on ApiException {
      _push = null;
    }
    final push = _push;
    _status = push == null
        ? NotificationsStatus.hidden
        : await _currentStatus();
    notifyListeners();
    if (push != null && _status == NotificationsStatus.on) {
      await _renew(push);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    final push = _push;
    if (push == null || _busy) {
      return;
    }
    _busy = true;
    _failed = false;
    notifyListeners();
    try {
      _status = enabled ? await _enable(push) : await _disable(push);
    } on ApiException {
      _failed = true;
    } on PushException {
      _failed = true;
    }
    _busy = false;
    notifyListeners();
  }

  Future<NotificationsStatus> _currentStatus() async {
    if (!_device.supported) {
      return NotificationsStatus.unsupported;
    }
    final permission = await _device.permission();
    final enabled = await _registration.enabled();
    return switch (permission) {
      PushPermission.denied => NotificationsStatus.denied,
      PushPermission.undetermined =>
        enabled ? NotificationsStatus.denied : NotificationsStatus.off,
      PushPermission.granted =>
        enabled ? NotificationsStatus.on : NotificationsStatus.off,
    };
  }

  Future<NotificationsStatus> _enable(PushSettings push) async {
    if (await _device.requestPermission() != PushPermission.granted) {
      return NotificationsStatus.denied;
    }
    await _registration.enable(push);
    return NotificationsStatus.on;
  }

  Future<NotificationsStatus> _disable(PushSettings push) async {
    await _registration.disable(push);
    return NotificationsStatus.off;
  }

  Future<void> _renew(PushSettings push) async {
    try {
      await _registration.enable(push);
    } on ApiException {
      // The registration made before is still valid.
    } on PushException {
      // The registration made before is still valid.
    }
  }
}
