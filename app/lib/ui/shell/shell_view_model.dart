import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/settings_repository.dart';
import '../../data/user_repository.dart';
import '../core/safe_change_notifier.dart';

enum ShellStatus { loading, loaded, error }

class ShellViewModel extends ChangeNotifier with SafeChangeNotifier {
  ShellViewModel(this._userRepository, this._settingsRepository);

  final UserRepository _userRepository;
  final SettingsRepository _settingsRepository;

  ShellStatus _status = ShellStatus.loading;
  String _userName = '';
  String _currency = '';

  ShellStatus get status => _status;
  String get userName => _userName;
  String get currency => _currency;

  Future<void> load() async {
    _status = ShellStatus.loading;
    notifyListeners();
    try {
      final user = await _userRepository.me();
      final currency = await _settingsRepository.defaultCurrency();
      _userName = user.name;
      _currency = currency;
      _status = ShellStatus.loaded;
    } on ApiException {
      _status = ShellStatus.error;
    }
    notifyListeners();
  }
}
