import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class CustomerPickerViewModel extends ChangeNotifier with SafeChangeNotifier {
  CustomerPickerViewModel(this._customers);

  final CustomerRepository _customers;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<Customer> _customerList = const [];
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  List<Customer> get customers => _customerList;

  Future<void> search(String query) async {
    final generation = ++_generation;
    _status = LoadStatus.loading;
    notifyListeners();
    try {
      final result = await _customers.list(query: query);
      if (generation != _generation) {
        return;
      }
      _customerList = result.items;
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      if (generation != _generation) {
        return;
      }
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }
}
