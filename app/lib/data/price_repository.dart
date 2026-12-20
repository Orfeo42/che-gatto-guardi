import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class PriceRepository {
  Future<List<DogPrice>> listByDog(String dogId);
  Future<DogPrice> create(String dogId, DogPriceInput input);
  Future<void> delete(String dogId, String priceId);
}

class ApiPriceRepository implements PriceRepository {
  ApiPriceRepository(this._client);

  final PricesClient _client;

  @override
  Future<List<DogPrice>> listByDog(String dogId) async {
    try {
      final result = await _client.listDogPrices(
        dogId: dogId,
        limit: maxPageSize,
      );
      return result.items;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<DogPrice> create(String dogId, DogPriceInput input) async {
    try {
      return await _client.createDogPrice(dogId: dogId, body: input);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> delete(String dogId, String priceId) async {
    try {
      await _client.deleteDogPrice(dogId: dogId, priceId: priceId);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
