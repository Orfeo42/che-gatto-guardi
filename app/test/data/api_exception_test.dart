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

  test('the problem detail of a response is kept', () {
    final error = DioException(
      requestOptions: RequestOptions(),
      response: Response(
        requestOptions: RequestOptions(),
        statusCode: 422,
        data: {'detail': 'nothing to bill'},
      ),
    );

    final exception = ApiException.from(error);

    expect(exception.failure, ApiFailure.invalid);
    expect(exception.detail, 'nothing to bill');
  });

  test('a response without a detail has none', () {
    final error = DioException(
      requestOptions: RequestOptions(),
      response: Response(
        requestOptions: RequestOptions(),
        statusCode: 409,
        data: 'plain text',
      ),
    );

    expect(ApiException.from(error).detail, isNull);
  });
}
