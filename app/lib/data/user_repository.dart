import 'package:cgg_api/generated/exports.dart';

import 'api_exception.dart';
import 'paging.dart';

abstract class UserRepository {
  Future<User> me();
  Future<List<User>> list();
}

class ApiUserRepository implements UserRepository {
  ApiUserRepository(this._client);

  final UsersClient _client;

  @override
  Future<User> me() async {
    try {
      return await _client.getMe();
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }

  @override
  Future<List<User>> list() async {
    try {
      final result = await _client.listUsers(limit: maxPageSize);
      return result.items;
    } on Object catch (error) {
      throw ApiException.from(error);
    }
  }
}
