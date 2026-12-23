import 'dart:io';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/device_repository.dart';
import 'package:che_gatto_guardi/data/timed_dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _timeout = Duration(milliseconds: 100);

/// Real connections, which the test binding replaces with a fixed answer.
class _RealHttp extends HttpOverrides {}

void main() {
  test('a silent server fails the request instead of blocking it', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((_) {});
    final dio = createTimedDio(
      'http://${server.address.address}:${server.port}',
      timeout: _timeout,
    );
    addTearDown(() => dio.close(force: true));

    await expectLater(
      HttpOverrides.runWithHttpOverrides(
        () => ApiDeviceRepository(DevicesClient(dio)).delete('device-1'),
        _RealHttp(),
      ),
      throwsA(
        isA<ApiException>().having(
          (error) => error.failure,
          'failure',
          ApiFailure.network,
        ),
      ),
    );
  });

  test('requests have a time limit by default', () {
    final options = createTimedDio('http://localhost').options;

    expect(options.connectTimeout, requestTimeout);
    expect(options.receiveTimeout, requestTimeout);
  });
}
