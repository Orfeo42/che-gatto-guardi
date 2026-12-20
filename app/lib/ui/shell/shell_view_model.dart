import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/user_repository.dart';
import '../core/safe_change_notifier.dart';

enum ShellStatus { loading, loaded, error }

class ShellViewModel extends ChangeNotifier with SafeChangeNotifier {
  ShellViewModel(this._userRepository);

  final UserRepository _userRepository;

  ShellStatus _status = ShellStatus.loading;
  String _userName = '';

  ShellStatus get status => _status;
  String get userName => _userName;

  Future<void> load() async {
    _status = ShellStatus.loading;
    notifyListeners();
    try {
      final user = await _userRepository.me();
      _userName = user.name;
      _status = ShellStatus.loaded;
    } on ApiException {
      _status = ShellStatus.error;
    }
    notifyListeners();
  }
}
