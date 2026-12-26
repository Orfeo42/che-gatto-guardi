import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the id the server gave to this device. No id means that
/// notifications are off.
abstract class DeviceStore {
  Future<String?> read();
  Future<void> write(String deviceId);
  Future<void> clear();
}

class PreferencesDeviceStore implements DeviceStore {
  const PreferencesDeviceStore(this._preferences);

  static const _key = 'push_device_id';

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(_key);

  @override
  Future<void> write(String deviceId) => _preferences.setString(_key, deviceId);

  @override
  Future<void> clear() => _preferences.remove(_key);
}
