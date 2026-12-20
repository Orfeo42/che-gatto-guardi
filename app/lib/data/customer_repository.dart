import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class CustomerRepository {
  Future<CustomerList> list({
    String? query,
    int offset = 0,
    int limit = customerPageSize,
  });
  Future<Customer> get(String id);
  Future<Customer> create(CustomerInput input);
  Future<Customer> update(String id, CustomerInput input);
  Future<void> delete(String id);
}

class ApiCustomerRepository implements CustomerRepository {
  ApiCustomerRepository(this._client);

  final CustomersClient _client;

  @override
  Future<CustomerList> list({
    String? query,
    int offset = 0,
    int limit = customerPageSize,
  }) async {
    try {
      return await _client.listCustomers(
        limit: limit,
        offset: offset,
        q: query,
      );
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Customer> get(String id) async {
    try {
      return await _client.getCustomer(customerId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Customer> create(CustomerInput input) async {
    try {
      return await _client.createCustomer(body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Customer> update(String id, CustomerInput input) async {
    try {
      return await _client.updateCustomer(customerId: id, body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.deleteCustomer(customerId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
