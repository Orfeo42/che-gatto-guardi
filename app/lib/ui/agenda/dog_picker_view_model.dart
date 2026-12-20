import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/dog_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class DogPickerViewModel extends ChangeNotifier with SafeChangeNotifier {
  DogPickerViewModel(this._customers, this._dogs);

  final CustomerRepository _customers;
  final DogRepository _dogs;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<Customer> _customerList = const [];
  Customer? _customer;
  List<Dog> _dogList = const [];
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  List<Customer> get customers => _customerList;
  Customer? get customer => _customer;
  List<Dog> get dogs => _dogList;

  Future<void> search(String query) async {
    final generation = ++_generation;
    _customer = null;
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

  Future<void> selectCustomer(Customer customer) async {
    final generation = ++_generation;
    _customer = customer;
    _status = LoadStatus.loading;
    notifyListeners();
    try {
      final dogs = await _dogs.listByCustomer(customer.id);
      if (generation != _generation) {
        return;
      }
      _dogList = dogs;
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

  void back() {
    _generation++;
    _customer = null;
    _status = LoadStatus.loaded;
    notifyListeners();
  }
}
