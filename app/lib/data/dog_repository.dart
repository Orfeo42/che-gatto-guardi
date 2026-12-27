import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class DogRepository {
  Future<List<Dog>> listByCustomer(String customerId);
  Future<DogSearchList> search({
    String? query,
    int offset = 0,
    int limit = dogPageSize,
  });
  Future<Dog> get(String id);
  Future<Dog> create(String customerId, DogInput input);
  Future<Dog> update(String id, DogInput input);
  Future<void> delete(String id);
  Future<Dog> putPhoto(String id, Uint8List bytes, String fileName);
  Future<void> deletePhoto(String id);
}

class ApiDogRepository implements DogRepository {
  ApiDogRepository(this._client, this._apiUri);

  final DogsClient _client;
  final Uri _apiUri;

  Dog _withResolvedPhoto(Dog dog) {
    final photoUrl = dog.photoUrl;
    return photoUrl == null
        ? dog
        : dog.copyWith(photoUrl: _apiUri.resolve(photoUrl).toString());
  }

  @override
  Future<List<Dog>> listByCustomer(String customerId) async {
    try {
      final result = await _client.listCustomerDogs(
        customerId: customerId,
        limit: maxPageSize,
      );
      return result.items.map(_withResolvedPhoto).toList();
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<DogSearchList> search({
    String? query,
    int offset = 0,
    int limit = dogPageSize,
  }) async {
    try {
      final result = await _client.listDogs(
        limit: limit,
        offset: offset,
        q: query,
      );
      return result.copyWith(
        items: [
          for (final item in result.items)
            item.copyWith(dog: _withResolvedPhoto(item.dog)),
        ],
      );
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Dog> get(String id) async {
    try {
      return _withResolvedPhoto(await _client.getDog(dogId: id));
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Dog> create(String customerId, DogInput input) async {
    try {
      final dog = await _client.createCustomerDog(
        customerId: customerId,
        body: input,
      );
      return _withResolvedPhoto(dog);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Dog> update(String id, DogInput input) async {
    try {
      final dog = await _client.updateDog(dogId: id, body: input);
      return _withResolvedPhoto(dog);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _client.deleteDog(dogId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Dog> putPhoto(String id, Uint8List bytes, String fileName) async {
    try {
      final dog = await _client.putDogPhoto(
        dogId: id,
        photo: MultipartFile.fromBytes(bytes, filename: fileName),
      );
      return _withResolvedPhoto(dog);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<void> deletePhoto(String id) async {
    try {
      await _client.deleteDogPhoto(dogId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
