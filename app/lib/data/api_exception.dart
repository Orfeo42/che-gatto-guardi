import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';

enum ApiFailure {
  validation,
  notFound,
  conflict,
  tooLarge,
  unsupportedMedia,
  invalid,
  server,
  network,
}

const _validationStatus = 400;
const _notFoundStatus = 404;
const _conflictStatus = 409;
const _tooLargeStatus = 413;
const _unsupportedMediaStatus = 415;
const _invalidStatus = 422;

class ApiException implements Exception {
  const ApiException(this.failure, {this.code});

  factory ApiException.from(Object error) {
    if (error is! DioException) {
      return const ApiException(ApiFailure.server);
    }
    final response = error.response;
    if (response == null) {
      return const ApiException(ApiFailure.network);
    }
    final data = response.data;
    final code = data is Map<String, Object?> && data['code'] is String
        ? ProblemCode.values
              .where((value) => value.value == data['code'])
              .firstOrNull
        : null;
    return ApiException(switch (response.statusCode) {
      _validationStatus => ApiFailure.validation,
      _notFoundStatus => ApiFailure.notFound,
      _conflictStatus => ApiFailure.conflict,
      _tooLargeStatus => ApiFailure.tooLarge,
      _unsupportedMediaStatus => ApiFailure.unsupportedMedia,
      _invalidStatus => ApiFailure.invalid,
      _ => ApiFailure.server,
    }, code: code);
  }

  final ApiFailure failure;
  final ProblemCode? code;
}
