import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a non Dio error maps to server', () {
    expect(ApiException.from(StateError('x')).failure, ApiFailure.server);
  });

  test('a Dio error without response maps to network', () {
    final error = DioException(requestOptions: RequestOptions());

    expect(ApiException.from(error).failure, ApiFailure.network);
  });
}
