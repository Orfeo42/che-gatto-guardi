import 'dart:typed_data';

import 'package:che_gatto_guardi/data/session_browser.dart';
import 'package:che_gatto_guardi/data/session_end.dart';
import 'package:che_gatto_guardi/data/timed_dio.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_adapter.dart';

const _fragment = '#/customers/1';

class _FakeBrowser implements SessionBrowser {
  final storage = <String, String>{};
  final restored = <String>[];
  int reloads = 0;

  @override
  Uri get page => Uri.parse('http://localhost/$_fragment');

  @override
  String get fragment => _fragment;

  @override
  String? read(String key) => storage[key];

  @override
  void write(String key, String value) => storage[key] = value;

  @override
  void remove(String key) => storage.remove(key);

  @override
  void restoreFragment(String fragment) => restored.add(fragment);

  @override
  void reload() => reloads++;
}

/// Answers 401 to the API and [probeStatus] to the probe, or fails it.
class _ProxyAdapter implements HttpClientAdapter {
  _ProxyAdapter({this.probeStatus = 401});

  final int? probeStatus;
  final probes = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.path != sessionProbePath) {
      return ResponseBody.fromString('Unauthorized', 401);
    }
    probes.add(options.uri);
    final status = probeStatus;
    if (status == null) {
      throw Exception('no connection');
    }
    return ResponseBody.fromString('', status);
  }

  @override
  void close({bool force = false}) {}
}

Dio _client(SessionEndInterceptor interceptor, _ProxyAdapter adapter) =>
    Dio(BaseOptions(baseUrl: baseUrl))
      ..httpClientAdapter = adapter
      ..interceptors.add(interceptor);

SessionEndInterceptor _interceptor(
  SessionBrowser? browser,
  _ProxyAdapter adapter,
) => SessionEndInterceptor(browser, Dio()..httpClientAdapter = adapter);

final Matcher _unauthorized = throwsA(
  isA<DioException>().having(
    (error) => error.response?.statusCode,
    'status',
    401,
  ),
);

void main() {
  test('calls failing together reload once and stay pending', () async {
    final browser = _FakeBrowser();
    final adapter = _ProxyAdapter();
    final interceptor = _interceptor(browser, adapter);
    var completed = 0;
    void count() => completed++;

    for (final dio in [
      _client(interceptor, adapter),
      _client(interceptor, adapter),
    ]) {
      dio.get<void>('/dogs').whenComplete(count).ignore();
    }
    await pumpEventQueue();
    _client(
      interceptor,
      adapter,
    ).get<void>('/dogs').whenComplete(count).ignore();
    await pumpEventQueue();

    expect(adapter.probes, [Uri.parse('http://localhost/oauth2/auth')]);
    expect(browser.reloads, 1);
    expect(completed, 0);
    expect(browser.storage[sessionFragmentKey], _fragment);
    expect(browser.storage[sessionReloadedAtKey], isNotNull);
  });

  for (final (name, status) in [
    ('a session', 202),
    ('no proxy', 404),
    ('a failing probe', null),
  ]) {
    test('with $name the error goes on', () async {
      final browser = _FakeBrowser();
      final adapter = _ProxyAdapter(probeStatus: status);
      final dio = _client(_interceptor(browser, adapter), adapter);

      await expectLater(dio.get<void>('/dogs'), _unauthorized);
      await expectLater(dio.get<void>('/dogs'), _unauthorized);

      expect(adapter.probes, hasLength(2));
      expect(browser.reloads, 0);
      expect(browser.storage, isEmpty);
    });
  }

  test('a second end right after a reload does not reload again', () async {
    final browser = _FakeBrowser();
    browser.storage[sessionReloadedAtKey] =
        '${DateTime.now().millisecondsSinceEpoch}';
    final adapter = _ProxyAdapter();
    final dio = _client(_interceptor(browser, adapter), adapter);

    await expectLater(dio.get<void>('/dogs'), _unauthorized);

    expect(browser.reloads, 0);
  });

  test('a later end reloads again', () async {
    final browser = _FakeBrowser();
    browser.storage[sessionReloadedAtKey] =
        '${DateTime.now().subtract(sessionReloadInterval).millisecondsSinceEpoch}';
    final adapter = _ProxyAdapter();
    final dio = _client(_interceptor(browser, adapter), adapter);

    dio.get<void>('/dogs').ignore();
    await pumpEventQueue();

    expect(browser.reloads, 1);
  });

  test('outside the web the error goes on without a probe', () async {
    final adapter = _ProxyAdapter();
    final interceptor = _interceptor(null, adapter);
    interceptor.restoreLocation();

    await expectLater(
      _client(interceptor, adapter).get<void>('/dogs'),
      _unauthorized,
    );

    expect(adapter.probes, isEmpty);
  });

  test('the location is restored once', () {
    final browser = _FakeBrowser();
    browser.storage[sessionFragmentKey] = _fragment;
    final interceptor = _interceptor(browser, _ProxyAdapter());

    interceptor.restoreLocation();
    interceptor.restoreLocation();

    expect(browser.restored, [_fragment]);
    expect(browser.storage, isEmpty);
  });

  test('the timed clients watch for the end of the session', () {
    expect(
      createTimedDio('http://localhost').interceptors,
      contains(sessionEnd),
    );
  });
}
