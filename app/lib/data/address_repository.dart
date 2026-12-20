import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class AddressRepository {
  Future<List<CustomerAddress>> list(String customerId);
  Future<CustomerAddress> create(String customerId, CustomerAddressInput input);
  Future<CustomerAddress> update(
    String customerId,
    String addressId,
    CustomerAddressInput input,
  );
  Future<void> delete(String customerId, String addressId);
}

class ApiAddressRepository implements AddressRepository {
  ApiAddressRepository(this._client);

  final AddressesClient _client;

  @override
  Future<List<CustomerAddress>> list(String customerId) async {
    try {
      final result = await _client.listCustomerAddresses(
        customerId: customerId,
        limit: maxPageSize,
      );
      return result.items;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<CustomerAddress> create(
    String customerId,
    CustomerAddressInput input,
  ) async {
    try {
      return await _client.createCustomerAddress(
        customerId: customerId,
        body: input,
      );
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<CustomerAddress> update(
    String customerId,
    String addressId,
    CustomerAddressInput input,
  ) async {
    try {
      return await _client.updateCustomerAddress(
        customerId: customerId,
        addressId: addressId,
        body: input,
      );
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> delete(String customerId, String addressId) async {
    try {
      await _client.deleteCustomerAddress(
        customerId: customerId,
        addressId: addressId,
      );
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
