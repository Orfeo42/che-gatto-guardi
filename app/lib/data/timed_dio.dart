import 'package:dio/dio.dart';

import 'session_browser.dart';
import 'session_end.dart';

const requestTimeout = Duration(seconds: 10);

/// One for all the clients, so that calls failing together reload only once.
final sessionEnd = SessionEndInterceptor(
  createSessionBrowser(),
  Dio(
    BaseOptions(connectTimeout: requestTimeout, receiveTimeout: requestTimeout),
  ),
);

/// A client whose requests fail, instead of waiting, when the server is silent.
Dio createTimedDio(String baseUrl, {Duration timeout = requestTimeout}) => Dio(
  BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: timeout,
    receiveTimeout: timeout,
  ),
)..interceptors.add(sessionEnd);
