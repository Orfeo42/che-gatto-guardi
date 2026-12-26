import 'dart:convert';
import 'dart:typed_data';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/settings_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_push.dart';

const _okStatus = 200;
const _serverErrorStatus = 500;
const _baseUrl = 'http://localhost/api/v1';
const _settingsPath = '/api/v1/settings';
const _servedCurrency = 'CHF';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({this.status = _okStatus, this.body = ''});

  final int status;
  final String body;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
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

ApiSettingsRepository _repository(_FakeAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: _baseUrl))..httpClientAdapter = adapter;
  return ApiSettingsRepository(SettingsClient(dio));
}

void main() {
  test('returns the served default currency', () async {
    final adapter = _FakeAdapter(
      body: jsonEncode({'default_currency': _servedCurrency}),
    );

    final currency = await _repository(adapter).defaultCurrency();

    expect(currency, _servedCurrency);
    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.uri.path, _settingsPath);
  });

  test('maps a 500 response to ApiException', () async {
    final adapter = _FakeAdapter(status: _serverErrorStatus, body: '{}');

    expect(
      _repository(adapter).defaultCurrency(),
      throwsA(isA<ApiException>()),
    );
  });

  test('maps a malformed 200 body to ApiException', () async {
    final adapter = _FakeAdapter(body: jsonEncode({'other': 1}));

    expect(
      _repository(adapter).defaultCurrency(),
      throwsA(isA<ApiException>()),
    );
  });

  test('returns the push settings of the server', () async {
    final adapter = _FakeAdapter(
      body: jsonEncode({
        'default_currency': _servedCurrency,
        'push': pushSettings.toJson(),
      }),
    );

    expect(await _repository(adapter).push(), pushSettings);
  });

  test('returns no push settings when the server has push off', () async {
    final adapter = _FakeAdapter(
      body: jsonEncode({'default_currency': _servedCurrency}),
    );

    expect(await _repository(adapter).push(), isNull);
  });
}
