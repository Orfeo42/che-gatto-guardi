import 'dart:typed_data';

import 'package:dio/dio.dart';

const baseUrl = 'http://localhost/api/v1';

class RecordingAdapter implements HttpClientAdapter {
  RecordingAdapter({this.status = 200, this.body = '{}', this.error});

  final int status;
  final String body;
  final Object? error;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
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

Dio dioWith(RecordingAdapter adapter) =>
    Dio(BaseOptions(baseUrl: baseUrl))..httpClientAdapter = adapter;
