import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';

abstract class SettingsRepository {
  Future<String> defaultCurrency();
}

class ApiSettingsRepository implements SettingsRepository {
  ApiSettingsRepository(this._client);

  final SettingsClient _client;

  @override
  Future<String> defaultCurrency() async {
    try {
      final settings = await _client.getSettings();
      return settings.defaultCurrency;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
