import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class ServiceRepository {
  Future<List<Service>> list();
  Future<Service> create(ServiceInput input);
  Future<Service> update(String id, ServiceInput input);
  Future<void> delete(String id);
}

class ApiServiceRepository implements ServiceRepository {
  ApiServiceRepository(this._client);

  final ServicesClient _client;

  @override
  Future<List<Service>> list() async {
    try {
      final result = await _client.listServices(limit: maxPageSize);
      return result.items;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Service> create(ServiceInput input) async {
    try {
      return await _client.createService(body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Service> update(String id, ServiceInput input) async {
    try {
      return await _client.updateService(serviceId: id, body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.deleteService(serviceId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
