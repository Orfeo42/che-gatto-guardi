import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/dog_repository.dart';
import '../../data/paging.dart';
import '../../data/price_repository.dart';
import '../../data/service_repository.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class DogDetailViewModel extends ChangeNotifier with SafeChangeNotifier {
  DogDetailViewModel(this.dogId, this._dogs, this._prices, this._services);

  final String dogId;
  final DogRepository _dogs;
  final PriceRepository _prices;
  final ServiceRepository _services;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  Dog? _dog;
  List<DogPrice> _priceList = const [];
  List<Service> _serviceList = const [];

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  Dog? get dog => _dog;
  List<Service> get services => _serviceList;

  String get currency =>
      _priceList.firstOrNull?.price.currency ?? defaultCurrency;

  List<DogPrice> get prices {
    final sorted = [..._priceList]
      ..sort((a, b) {
        final byService = serviceName(a.serviceId)
            .compareTo(serviceName(b.serviceId));
        return byService != 0 ? byService : b.validFrom.compareTo(a.validFrom);
      });
    return sorted;
  }

  String serviceName(String serviceId) {
    for (final service in _serviceList) {
      if (service.id == serviceId) {
        return service.name;
      }
    }
    return serviceId;
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      _dog = await _dogs.get(dogId);
      _priceList = await _prices.listByDog(dogId);
      _serviceList = await _services.list();
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      _failure = error.failure;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> update(DogInput input) async {
    _dog = await _dogs.update(dogId, input);
    notifyListeners();
  }

  Future<void> delete() => _dogs.delete(dogId);

  Future<void> putPhoto(Uint8List bytes, String fileName) async {
    if (bytes.length > maxPhotoBytes) {
      throw const ApiException(ApiFailure.tooLarge);
    }
    _dog = await _dogs.putPhoto(dogId, bytes, fileName);
    notifyListeners();
  }

  Future<void> deletePhoto() async {
    await _dogs.deletePhoto(dogId);
    _dog = await _dogs.get(dogId);
    notifyListeners();
  }

  Future<void> addPrice(DogPriceInput input) async {
    await _prices.create(dogId, input);
    _priceList = await _prices.listByDog(dogId);
    notifyListeners();
  }

  Future<void> deletePrice(DogPrice price) async {
    await _prices.delete(dogId, price.id);
    _priceList = await _prices.listByDog(dogId);
    notifyListeners();
  }
}
