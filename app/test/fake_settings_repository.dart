import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/settings_repository.dart';

const testCurrency = 'CHF';

class FakeSettingsRepository implements SettingsRepository {
  bool failing = false;
  int calls = 0;
  PushSettings? pushSettings;

  @override
  Future<String> defaultCurrency() async {
    calls++;
    if (failing) {
      throw const ApiException(ApiFailure.network);
    }
    return testCurrency;
  }

  @override
  Future<PushSettings?> push() async {
    if (failing) {
      throw const ApiException(ApiFailure.network);
    }
    return pushSettings;
  }
}
