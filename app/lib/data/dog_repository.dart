import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class DogRepository {
  Future<List<Dog>> listByCustomer(String customerId);
  Future<Dog> get(String id);
  Future<Dog> create(String customerId, DogInput input);
  Future<Dog> update(String id, DogInput input);
  Future<void> delete(String id);
  Future<Dog> putPhoto(String id, Uint8List bytes, String fileName);
  Future<void> deletePhoto(String id);
}

class ApiDogRepository implements DogRepository {
  ApiDogRepository(this._client);

  final DogsClient _client;

  @override
  Future<List<Dog>> listByCustomer(String customerId) async {
    try {
      final result = await _client.listCustomerDogs(
        customerId: customerId,
        limit: maxPageSize,
      );
      return result.items;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Dog> get(String id) async {
    try {
      return await _client.getDog(dogId: id);
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Dog> create(String customerId, DogInput input) async {
    try {
      return await _client.createCustomerDog(
        customerId: customerId,
        body: input,
      );
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<Dog> update(String id, DogInput input) async {
    try {
      return await _client.updateDog(dogId: id, body: input);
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
      return await _client.putDogPhoto(
        dogId: id,
        photo: MultipartFile.fromBytes(bytes, filename: fileName),
      );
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
