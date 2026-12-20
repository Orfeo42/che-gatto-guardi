import 'address_repository.dart';
import 'customer_repository.dart';
import 'dog_repository.dart';
import 'price_repository.dart';
import 'service_repository.dart';

class Repositories {
  const Repositories({
    required this.customers,
    required this.addresses,
    required this.dogs,
    required this.services,
    required this.prices,
  });

  final CustomerRepository customers;
  final AddressRepository addresses;
  final DogRepository dogs;
  final ServiceRepository services;
  final PriceRepository prices;
}
