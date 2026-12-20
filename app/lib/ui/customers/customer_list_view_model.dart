import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../core/load_status.dart';

class CustomerListViewModel extends ChangeNotifier {
  CustomerListViewModel(this._repository);

  final CustomerRepository _repository;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<Customer> _customers = const [];
  int _total = 0;
  String _query = '';
  bool _loadingMore = false;
  int _generation = 0;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  List<Customer> get customers => _customers;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _customers.length < _total;
  String get query => _query;

  Future<void> load({String? query}) async {
    _query = query ?? _query;
    final generation = ++_generation;
    _status = LoadStatus.loading;
    notifyListeners();
    try {
      final result = await _repository.list(query: _query);
      if (generation != _generation) {
        return;
      }
      _customers = result.items;
      _total = result.total;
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

  Future<void> loadMore() async {
    if (_loadingMore || !hasMore) {
      return;
    }
    final generation = _generation;
    _loadingMore = true;
    notifyListeners();
    try {
      final result = await _repository.list(
        query: _query,
        offset: _customers.length,
      );
      if (generation == _generation) {
        _customers = [..._customers, ...result.items];
        _total = result.total;
      }
    } on ApiException catch (error) {
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    _loadingMore = false;
    notifyListeners();
  }

  Future<Customer> create(CustomerInput input) async {
    final customer = await _repository.create(input);
    await load();
    return customer;
  }
}
