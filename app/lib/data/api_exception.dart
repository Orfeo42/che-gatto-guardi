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
  const ApiException(this.failure, {this.detail});

  factory ApiException.from(Object error) {
    if (error is! DioException) {
      return const ApiException(ApiFailure.server);
    }
    final response = error.response;
    if (response == null) {
      return const ApiException(ApiFailure.network);
    }
    final data = response.data;
    final detail = data is Map<String, Object?> && data['detail'] is String
        ? data['detail'] as String
        : null;
    return ApiException(switch (response.statusCode) {
      _validationStatus => ApiFailure.validation,
      _notFoundStatus => ApiFailure.notFound,
      _conflictStatus => ApiFailure.conflict,
      _tooLargeStatus => ApiFailure.tooLarge,
      _unsupportedMediaStatus => ApiFailure.unsupportedMedia,
      _invalidStatus => ApiFailure.invalid,
      _ => ApiFailure.server,
    }, detail: detail);
  }

  final ApiFailure failure;
  final String? detail;
}
