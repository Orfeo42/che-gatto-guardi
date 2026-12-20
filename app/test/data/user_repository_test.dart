import 'dart:convert';
import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/user_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _okStatus = 200;
const _serverErrorStatus = 500;
const _baseUrl = 'http://localhost/api/v1';
const _userId = 'user-id';
const _userName = 'Local user';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({this.status = _okStatus, this.body = '', this.error});

  final int status;
  final String body;
  final Object? error;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (error != null) {
      throw error!;
    }
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiUserRepository _repository(_FakeAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: _baseUrl))
    ..httpClientAdapter = adapter;
  return ApiUserRepository(UsersClient(dio));
}

void main() {
  test('returns the user on a valid 200 body', () async {
    final adapter = _FakeAdapter(
      body: jsonEncode({
        'id': _userId,
        'oidc_subject': 'subject',
        'name': _userName,
        'email': 'local@example.com',
        'role': 'admin',
        'calendar_id': null,
      }),
    );

    final user = await _repository(adapter).me();

    expect(user.id, _userId);
    expect(user.name, _userName);
  });

  test('maps a 500 response to ApiException', () async {
    final adapter = _FakeAdapter(status: _serverErrorStatus, body: '{}');

    expect(_repository(adapter).me(), throwsA(isA<ApiException>()));
  });

  test('maps a connection error to ApiException', () async {
    final adapter = _FakeAdapter(
      error: DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'unreachable',
      ),
    );

    expect(_repository(adapter).me(), throwsA(isA<ApiException>()));
  });

  test('maps a malformed 200 body to ApiException', () async {
    final adapter = _FakeAdapter(body: jsonEncode({'id': _userId}));

    expect(_repository(adapter).me(), throwsA(isA<ApiException>()));
  });

  test('list returns the users', () async {
    final adapter = _FakeAdapter(
      body: jsonEncode({
        'items': [
          {
            'id': _userId,
            'oidc_subject': 'subject',
            'name': _userName,
            'email': 'local@example.com',
            'role': 'admin',
            'calendar_id': null,
          },
        ],
        'total': 1,
      }),
    );

    final users = await _repository(adapter).list();

    expect(users.single.name, _userName);
  });

  test('list maps a 500 response to ApiException', () async {
    final adapter = _FakeAdapter(status: _serverErrorStatus, body: '{}');

    expect(_repository(adapter).list(), throwsA(isA<ApiException>()));
  });
}
