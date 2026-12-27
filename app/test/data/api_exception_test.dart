import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _response(int status, Object? data) => DioException(
  requestOptions: RequestOptions(),
  response: Response(
    requestOptions: RequestOptions(),
    statusCode: status,
    data: data,
  ),
);

void main() {
  test('a non Dio error maps to server', () {
    expect(ApiException.from(StateError('x')).failure, ApiFailure.server);
  });

  test('a Dio error without response maps to network', () {
    final error = DioException(requestOptions: RequestOptions());

    expect(ApiException.from(error).failure, ApiFailure.network);
  });

  test('the problem code of a response is parsed', () {
    final exception = ApiException.from(
      _response(409, {'code': 'appointment_not_billable'}),
    );

    expect(exception.failure, ApiFailure.conflict);
    expect(exception.code, ProblemCode.appointmentNotBillable);
  });

  test('every problem code is parsed', () {
    for (final code in ProblemCode.values) {
      expect(
        ApiException.from(_response(409, {'code': code.value})).code,
        code,
      );
    }
  });

  test('an unknown problem code is ignored', () {
    final exception = ApiException.from(
      _response(409, {'code': 'from_the_future'}),
    );

    expect(exception.failure, ApiFailure.conflict);
    expect(exception.code, isNull);
  });

  test('a response without a code has none', () {
    expect(ApiException.from(_response(409, {'title': 'x'})).code, isNull);
    expect(ApiException.from(_response(409, {'code': 7})).code, isNull);
  });

  test('a response without a body has no code', () {
    expect(ApiException.from(_response(409, 'plain text')).code, isNull);
    expect(ApiException.from(_response(409, null)).code, isNull);
  });
}
