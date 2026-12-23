import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';

abstract class DeviceRepository {
  /// Returns the id of the device.
  Future<String> register({
    required String token,
    required DevicePlatform platform,
    required DeviceLocale locale,
  });
  Future<void> delete(String id);
}

class ApiDeviceRepository implements DeviceRepository {
  ApiDeviceRepository(this._client);

  final DevicesClient _client;

  @override
  Future<String> register({
    required String token,
    required DevicePlatform platform,
    required DeviceLocale locale,
  }) async {
    try {
      final device = await _client.registerDevice(
        body: DeviceInput(token: token, platform: platform, locale: locale),
      );
      return device.id;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.deleteDevice(deviceId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
