import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/foundation.dart';

import '../../data/address_repository.dart';
import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/data_changes.dart';
import '../../data/dog_repository.dart';
import '../core/load_status.dart';
import '../core/safe_change_notifier.dart';

class CustomerDetailViewModel extends ChangeNotifier with SafeChangeNotifier {
  CustomerDetailViewModel(
    this.customerId,
    this._customers,
    this._addresses,
    this._dogs, {
    this._dataChanges,
  });

  final String customerId;
  final CustomerRepository _customers;
  final AddressRepository _addresses;
  final DogRepository _dogs;
  final DataChanges? _dataChanges;

  LoadStatus _status = LoadStatus.loading;
  ApiFailure _failure = ApiFailure.server;
  Customer? _customer;
  List<CustomerAddress> _addressList = const [];
  List<Dog> _dogList = const [];
  ApiFailure? _reloadFailure;

  LoadStatus get status => _status;
  ApiFailure get failure => _failure;
  Customer? get customer => _customer;
  List<CustomerAddress> get addresses => _addressList;
  List<Dog> get dogs => _dogList;
  ApiFailure? get reloadFailure => _reloadFailure;

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    await _fetch();
  }

  Future<void> _fetch() async {
    _reloadFailure = null;
    try {
      final customer = await _customers.get(customerId);
      final addresses = await _addresses.list(customerId);
      final dogs = await _dogs.listByCustomer(customerId);
      _customer = customer;
      _addressList = addresses;
      _dogList = dogs;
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

  Future<void> updateCustomer(CustomerInput input) async {
    await _customers.update(customerId, input);
    _dataChanges?.announce(DataChange.customer);
    await _fetch();
  }

  Future<void> deleteCustomer() async {
    await _customers.delete(customerId);
    _dataChanges?.announce(DataChange.customer);
  }

  Future<void> saveAddress(
    CustomerAddress? existing,
    CustomerAddressInput input,
  ) async {
    if (existing == null) {
      await _addresses.create(customerId, input);
    } else {
      await _addresses.update(customerId, existing.id, input);
    }
    await _fetch();
  }

  Future<void> makeDefault(CustomerAddress address) => saveAddress(
    address,
    CustomerAddressInput(
      label: address.label,
      street: address.street,
      city: address.city,
      zip: address.zip,
      notes: address.notes,
      isDefault: true,
    ),
  );

  Future<void> deleteAddress(CustomerAddress address) async {
    await _addresses.delete(customerId, address.id);
    await _fetch();
  }

  Future<Dog> createDog(DogInput input) async {
    final dog = await _dogs.create(customerId, input);
    await _fetch();
    return dog;
  }

  Future<void> refresh() => _fetch();
}
