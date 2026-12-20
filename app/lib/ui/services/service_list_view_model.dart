import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/service_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class ServiceListViewModel extends ChangeNotifier with SafeChangeNotifier {
  ServiceListViewModel(this._repository);

  final ServiceRepository _repository;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  List<Service> _services = const [];

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  List<Service> get services => _services;

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      _services = await _repository.list();
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> save(Service? existing, ServiceInput input) async {
    if (existing == null) {
      await _repository.create(input);
    } else {
      await _repository.update(existing.id, input);
    }
    await _fetch();
  }

  Future<void> delete(Service service) async {
    await _repository.delete(service.id);
    await _fetch();
  }
}
