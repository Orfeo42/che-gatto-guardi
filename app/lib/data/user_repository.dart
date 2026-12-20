import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';

import 'api_exception.dart';

abstract class UserRepository {
  Future<User> me();
}

class ApiUserRepository implements UserRepository {
  ApiUserRepository(this._client);

  final UsersClient _client;

  @override
  Future<User> me() async {
    try {
      return await _client.getMe();
    } on DioException {
      throw const ApiException();
    }
  }
}
