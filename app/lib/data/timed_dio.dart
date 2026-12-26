import 'package:dio/dio.dart';

const requestTimeout = Duration(seconds: 10);

/// A client whose requests fail, instead of waiting, when the server is silent.
Dio createTimedDio(String baseUrl, {Duration timeout = requestTimeout}) => Dio(
  BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: timeout,
    receiveTimeout: timeout,
  ),
);
