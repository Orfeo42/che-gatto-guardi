import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/address_repository.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/customer_repository.dart';
import 'package:che_gatto_guardi/data/dog_repository.dart';
import 'package:che_gatto_guardi/data/paging.dart';
import 'package:che_gatto_guardi/data/price_repository.dart';
import 'package:che_gatto_guardi/data/repositories.dart';
import 'package:che_gatto_guardi/data/service_repository.dart';

const customerId = 'customer-1';
const secondCustomerId = 'customer-2';
const dogId = 'dog-1';
const serviceId = 'service-1';
const priceId = 'price-1';
const photoUrl = 'http://localhost/photo.jpg';

const customerOne = Customer(
  id: customerId,
  name: 'Mario Rossi',
  phone: '3331234567',
  email: 'mario@example.com',
  notes: 'Ring twice',
);
const customerTwo = Customer(
  id: secondCustomerId,
  name: 'Anna Verdi',
  phone: null,
  email: null,
  notes: null,
);
const defaultAddress = CustomerAddress(
  id: 'address-1',
  customerId: customerId,
  label: 'Home',
  street: 'Via Roma 1',
  city: 'Milano',
  zip: '20100',
  notes: null,
  isDefault: true,
);
const otherAddress = CustomerAddress(
  id: 'address-2',
  customerId: customerId,
  label: 'Office',
  street: 'Via Po 2',
  city: 'Torino',
  zip: '10100',
  notes: null,
  isDefault: false,
);
const dogOne = Dog(
  id: dogId,
  customerId: customerId,
  name: 'Rex',
  breed: 'Labrador',
  notes: null,
  photoUrl: photoUrl,
);
const dogWithoutPhoto = Dog(
  id: 'dog-2',
  customerId: customerId,
  name: 'Luna',
  breed: null,
  notes: null,
  photoUrl: null,
);
const walkService = Service(
  id: serviceId,
  name: 'Walk',
  unit: ServiceUnit.hour,
);
const boardingService = Service(
  id: 'service-2',
  name: 'Boarding',
  unit: ServiceUnit.night,
);
const walkPrice = DogPrice(
  id: priceId,
  dogId: dogId,
  serviceId: serviceId,
  price: Money(amountMinor: 1250, currency: 'EUR'),
  validFrom: '2026-01-15',
);
const laterWalkPrice = DogPrice(
  id: 'price-2',
  dogId: dogId,
  serviceId: serviceId,
  price: Money(amountMinor: 1500, currency: 'EUR'),
  validFrom: '2026-06-01',
);

class FakeCustomerRepository implements CustomerRepository {
  List<Customer> customers = [customerOne, customerTwo];
  int total = 2;
  ApiFailure? failure;
  final queries = <String?>[];
  final offsets = <int>[];
  final limits = <int>[];
  final created = <CustomerInput>[];
  final updated = <CustomerInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<CustomerList> list({
    String? query,
    int offset = 0,
    int limit = customerPageSize,
  }) async {
    queries.add(query);
    offsets.add(offset);
    limits.add(limit);
    _check();
    return CustomerList(items: customers, total: total);
  }

  @override
  Future<Customer> get(String id) async {
    _check();
    return customers.firstWhere(
      (customer) => customer.id == id,
      orElse: () => customerOne,
    );
  }

  @override
  Future<Customer> create(CustomerInput input) async {
    _check();
    created.add(input);
    return Customer(
      id: 'new-customer',
      name: input.name,
      phone: input.phone,
      email: input.email,
      notes: input.notes,
    );
  }

  @override
  Future<Customer> update(String id, CustomerInput input) async {
    _check();
    updated.add(input);
    return customerOne;
  }

  @override
  Future<void> delete(String id) async {
    _check();
    deleted.add(id);
  }
}

class FakeAddressRepository implements AddressRepository {
  List<CustomerAddress> addresses = [defaultAddress, otherAddress];
  ApiFailure? failure;
  final created = <CustomerAddressInput>[];
  final updated = <CustomerAddressInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<List<CustomerAddress>> list(String customerId) async {
    _check();
    return addresses;
  }

  @override
  Future<CustomerAddress> create(
    String customerId,
    CustomerAddressInput input,
  ) async {
    _check();
    created.add(input);
    return defaultAddress;
  }

  @override
  Future<CustomerAddress> update(
    String customerId,
    String addressId,
    CustomerAddressInput input,
  ) async {
    _check();
    updated.add(input);
    return defaultAddress;
  }

  @override
  Future<void> delete(String customerId, String addressId) async {
    _check();
    deleted.add(addressId);
  }
}

class FakeDogRepository implements DogRepository {
  Dog dog = dogOne;
  List<Dog> dogs = [dogOne, dogWithoutPhoto];
  ApiFailure? failure;
  final created = <DogInput>[];
  final updated = <DogInput>[];
  final deleted = <String>[];
  final uploads = <String>[];
  int photoDeletions = 0;

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<List<Dog>> listByCustomer(String customerId) async {
    _check();
    return dogs;
  }

  @override
  Future<Dog> get(String id) async {
    _check();
    return dog;
  }

  @override
  Future<Dog> create(String customerId, DogInput input) async {
    _check();
    created.add(input);
    return dogOne;
  }

  @override
  Future<Dog> update(String id, DogInput input) async {
    _check();
    updated.add(input);
    return dog;
  }

  @override
  Future<void> delete(String id) async {
    _check();
    deleted.add(id);
  }

  @override
  Future<Dog> putPhoto(String id, Uint8List bytes, String fileName) async {
    _check();
    uploads.add(fileName);
    return dog;
  }

  @override
  Future<void> deletePhoto(String id) async {
    _check();
    photoDeletions++;
    dog = dogWithoutPhoto;
  }
}

class FakeServiceRepository implements ServiceRepository {
  List<Service> services = [walkService, boardingService];
  ApiFailure? failure;
  ApiFailure? listFailure;
  final created = <ServiceInput>[];
  final updated = <ServiceInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<List<Service>> list() async {
    if (listFailure != null) {
      throw ApiException(listFailure!);
    }
    _check();
    return services;
  }

  @override
  Future<Service> create(ServiceInput input) async {
    _check();
    created.add(input);
    return walkService;
  }

  @override
  Future<Service> update(String id, ServiceInput input) async {
    _check();
    updated.add(input);
    return walkService;
  }

  @override
  Future<void> delete(String id) async {
    _check();
    deleted.add(id);
  }
}

class FakePriceRepository implements PriceRepository {
  List<DogPrice> prices = [walkPrice, laterWalkPrice];
  ApiFailure? failure;
  final created = <DogPriceInput>[];
  final deleted = <String>[];

  void _check() {
    if (failure != null) {
      throw ApiException(failure!);
    }
  }

  @override
  Future<List<DogPrice>> listByDog(String dogId) async {
    _check();
    return prices;
  }

  @override
  Future<DogPrice> create(String dogId, DogPriceInput input) async {
    _check();
    created.add(input);
    return walkPrice;
  }

  @override
  Future<void> delete(String dogId, String priceId) async {
    _check();
    deleted.add(priceId);
  }
}

class FakeRepositories {
  final customers = FakeCustomerRepository();
  final addresses = FakeAddressRepository();
  final dogs = FakeDogRepository();
  final services = FakeServiceRepository();
  final prices = FakePriceRepository();

  Repositories get repositories => Repositories(
    customers: customers,
    addresses: addresses,
    dogs: dogs,
    services: services,
    prices: prices,
  );
}
