import 'dart:async';
import 'dart:typed_data';

import 'package:che_gatto_guardi/data/session_browser.dart';
import 'package:che_gatto_guardi/data/session_edits.dart';
import 'package:che_gatto_guardi/data/session_end.dart';
import 'package:che_gatto_guardi/data/timed_dio.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_session_browser.dart';
import 'recording_adapter.dart';

const _fragment = FakeSessionBrowser.location;

/// Answers [probeStatus] to the probe, or fails it, and to the API 401 as
/// many times as [refusals], then 200.
class _ProxyAdapter implements HttpClientAdapter {
  _ProxyAdapter({this.probeStatus = 401, this.refusals});

  final int? refusals;
  final calls = <RequestOptions>[];
  final bodies = <int>[];

  final int? probeStatus;
  final probes = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.path != sessionProbePath) {
      calls.add(options);
      bodies.add(
        await requestStream?.fold<int>(0, (sum, chunk) => sum + chunk.length) ??
            0,
      );
      final accepted = refusals != null && calls.length > refusals!;
      return ResponseBody.fromString('', accepted ? 200 : 401);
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
    final browser = FakeSessionBrowser();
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

  test('with a session again the call is sent once more', () async {
    final browser = FakeSessionBrowser();
    final adapter = _ProxyAdapter(probeStatus: 202, refusals: 1);
    final dio = _client(_interceptor(browser, adapter), adapter);

    final response = await dio.post<void>('/dogs', data: {'name': 'Rex'});

    expect(response.statusCode, 200);
    expect(adapter.calls.map((call) => call.method), ['POST', 'POST']);
    expect(adapter.bodies.first, adapter.bodies.last);
    expect(browser.reloads, 0);
  });

  test('a multipart body is sent once more too', () async {
    final adapter = _ProxyAdapter(probeStatus: 202, refusals: 1);
    final dio = _client(_interceptor(FakeSessionBrowser(), adapter), adapter);

    await dio.put<void>(
      '/dogs/1/photo',
      data: FormData.fromMap({
        'photo': MultipartFile.fromBytes([1, 2, 3], filename: 'rex.png'),
      }),
    );

    expect(adapter.bodies, hasLength(2));
    expect(adapter.bodies.first, adapter.bodies.last);
  });

  test('a call refused again is not sent a third time', () async {
    final adapter = _ProxyAdapter(probeStatus: 202);
    final dio = _client(_interceptor(FakeSessionBrowser(), adapter), adapter);

    await expectLater(dio.get<void>('/dogs'), _unauthorized);

    expect(adapter.calls, hasLength(2));
    expect(adapter.probes, hasLength(1));
  });

  test('a hidden page waits to be visible before the probe', () async {
    final browser = FakeSessionBrowser()..hidden = Completer<void>();
    final adapter = _ProxyAdapter();
    final dio = _client(_interceptor(browser, adapter), adapter);

    dio.get<void>('/dogs').ignore();
    await pumpEventQueue();

    expect(adapter.probes, isEmpty);
    expect(browser.reloads, 0);

    browser.hidden!.complete();
    await pumpEventQueue();

    expect(adapter.probes, hasLength(1));
    expect(browser.reloads, 1);
  });

  test('the unsaved values are stored only when the session ends', () async {
    final browser = FakeSessionBrowser();
    final adapter = _ProxyAdapter();
    final interceptor = _interceptor(browser, adapter);
    interceptor.edits.register('form', () => {'name': 'Rex'});

    expect(browser.storage, isEmpty);
    _client(interceptor, adapter).get<void>('/dogs').ignore();
    await pumpEventQueue();

    final edits = SessionEdits(browser)..takeStored();
    expect(browser.storage, isNot(contains('session-end.edits')));
    expect(edits.take('form'), {'name': 'Rex'});
    expect(edits.take('form'), isNull);
  });

  test('stored values of another shape are dropped', () {
    for (final stored in ['not json', '[1]', '{"form": {"values": 1}}']) {
      final browser = FakeSessionBrowser();
      browser.storage['session-end.edits'] = stored;

      final edits = SessionEdits(browser)..takeStored();

      expect(edits.take('form'), isNull);
      expect(browser.storage, isEmpty);
    }
  });

  test('a screen without unsaved values stores nothing', () {
    final browser = FakeSessionBrowser();
    final edits = SessionEdits(browser);
    Map<String, Object?>? values;
    Map<String, Object?>? read() => values;
    edits.register('form', read);
    edits.save();
    expect(browser.storage, isEmpty);

    edits.unregister('form', read);
    values = {'name': 'Rex'};
    edits.save();
    expect(browser.storage, isEmpty);
  });

  test('values not yet taken survive a second end of the session', () {
    final browser = FakeSessionBrowser();
    SessionEdits(browser)
      ..register('form', () => {'name': 'Rex'})
      ..save();

    (SessionEdits(browser)..takeStored()).save();

    final edits = SessionEdits(browser)..takeStored();
    expect(edits.take('form'), {'name': 'Rex'});
  });

  for (final (address, kept) in [
    (FakeSessionBrowser.location, true),
    ('#/agenda', false),
    ('', false),
  ]) {
    test('the values of an editor at "$address" are kept: $kept', () {
      final browser = FakeSessionBrowser();
      final before = SessionEdits(browser)
        ..register(
          'form',
          () => {'name': 'Rex'},
          address: FakeSessionBrowser.location.substring(1),
        );
      expect(before.save(), '/customers/1');
      browser.fragment = address;

      final edits = SessionEdits(browser)..takeStored();

      expect(edits.take('form') != null, kept);
      expect(browser.storage, isEmpty);
    });
  }

  test('the login returns to an editor with unsaved values', () async {
    final browser = FakeSessionBrowser();
    final adapter = _ProxyAdapter();
    final interceptor = _interceptor(browser, adapter);
    interceptor.edits.register(
      'form',
      () => {'name': 'Rex'},
      address: '/agenda/new',
    );

    _client(interceptor, adapter).get<void>('/dogs').ignore();
    await pumpEventQueue();

    expect(browser.fragment, '#/agenda/new');
    expect(browser.storage[sessionFragmentKey], '#/agenda/new');
  });

  for (final (name, status) in [('no proxy', 404), ('a failing probe', null)]) {
    test('with $name the error goes on', () async {
      final browser = FakeSessionBrowser();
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
    final browser = FakeSessionBrowser();
    browser.storage[sessionReloadedAtKey] =
        '${DateTime.now().millisecondsSinceEpoch}';
    final adapter = _ProxyAdapter();
    final dio = _client(_interceptor(browser, adapter), adapter);

    await expectLater(dio.get<void>('/dogs'), _unauthorized);

    expect(browser.reloads, 0);
  });

  test('a later end reloads again', () async {
    final browser = FakeSessionBrowser();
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
    final browser = FakeSessionBrowser();
    browser.storage[sessionFragmentKey] = _fragment;
    final interceptor = _interceptor(browser, _ProxyAdapter());

    interceptor.restoreLocation();
    interceptor.restoreLocation();

    expect(browser.restored, [_fragment]);
    expect(browser.storage, isEmpty);
    expect(browser.kept, [sessionFragmentKey, sessionFragmentKey]);
  });

  test('the timed clients watch for the end of the session', () {
    expect(
      createTimedDio('http://localhost').interceptors,
      contains(sessionEnd),
    );
  });

  test('a screen the login does not return to keeps its values', () {
    final browser = FakeSessionBrowser();
    final before = SessionEdits(browser)
      ..register(
        'form',
        () => {'name': 'Rex'},
        address: FakeSessionBrowser.location.substring(1),
        returnTo: false,
      );

    expect(before.save(), isNull);

    final edits = SessionEdits(browser)..takeStored();
    expect(edits.take('form'), {'name': 'Rex'});
  });
}
