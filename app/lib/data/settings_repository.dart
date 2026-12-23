import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';

abstract class SettingsRepository {
  Future<String> defaultCurrency();

  /// Returns null when the server does not send push notifications.
  Future<PushSettings?> push();
}

class ApiSettingsRepository implements SettingsRepository {
  ApiSettingsRepository(this._client);

  final SettingsClient _client;

  @override
  Future<String> defaultCurrency() async => (await _settings()).defaultCurrency;

  @override
  Future<PushSettings?> push() async => (await _settings()).push;

  Future<Settings> _settings() async {
    try {
      return await _client.getSettings();
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
