import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/api_exception.dart';
import '../../data/data_changes.dart';
import '../../data/dog_repository.dart';
import '../../data/price_repository.dart';
import '../../data/service_repository.dart';
import '../core/limits.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class DogDetailViewModel extends ChangeNotifier with SafeChangeNotifier {
  DogDetailViewModel(
    this.dogId,
    this._dogs,
    this._prices,
    this._services,
    this._defaultCurrency, {
    this._dataChanges,
  });

  final String dogId;
  final DogRepository _dogs;
  final PriceRepository _prices;
  final ServiceRepository _services;
  final String _defaultCurrency;
  final DataChanges? _dataChanges;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  Dog? _dog;
  List<DogPrice> _priceList = const [];
  List<Service> _serviceList = const [];
  ApiFailure? _reloadFailure;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  Dog? get dog => _dog;
  List<Service> get services => _serviceList;
  ApiFailure? get reloadFailure => _reloadFailure;

  String get currency =>
      _priceList.firstOrNull?.price.currency ?? _defaultCurrency;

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
    _reloadFailure = null;
    try {
      final dog = await _dogs.get(dogId);
      final prices = await _prices.listByDog(dogId);
      final services = await _services.list();
      _dog = dog;
      _priceList = prices;
      _serviceList = services;
      _status = LoadStatus.loaded;
    } on ApiException catch (error) {
      if (_status == LoadStatus.loaded) {
        _reloadFailure = error.failure;
      } else {
        _failure = error.failure;
        _status = LoadStatus.error;
      }
    }
    notifyListeners();
  }

  Future<void> update(DogInput input) async {
    _reloadFailure = null;
    _dog = await _dogs.update(dogId, input);
    _dataChanges?.announce(DataChange.dog);
    notifyListeners();
  }

  Future<void> delete() async {
    await _dogs.delete(dogId);
    _dataChanges?.announce(DataChange.dog);
  }

  Future<void> putPhoto(Uint8List bytes, String fileName) async {
    if (bytes.length > maxPhotoBytes) {
      throw const ApiException(ApiFailure.tooLarge);
    }
    _reloadFailure = null;
    _dog = await _dogs.putPhoto(dogId, bytes, fileName);
    _dataChanges?.announce(DataChange.dog);
    notifyListeners();
  }

  Future<void> deletePhoto() async {
    await _dogs.deletePhoto(dogId);
    _dataChanges?.announce(DataChange.dog);
    await _fetch();
  }

  Future<void> addPrice(DogPriceInput input) async {
    await _prices.create(dogId, input);
    await _fetch();
  }

  Future<void> deletePrice(DogPrice price) async {
    await _prices.delete(dogId, price.id);
    await _fetch();
  }
}
