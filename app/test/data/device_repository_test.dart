import 'dart:convert';

import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/data/device_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_adapter.dart';

const _notFoundStatus = 404;
const _noContentStatus = 204;

ApiDeviceRepository _repository(RecordingAdapter adapter) =>
    ApiDeviceRepository(DevicesClient(dioWith(adapter)));

void main() {
  test('registers the token and returns the device id', () async {
    final adapter = RecordingAdapter(
      body: jsonEncode({'id': 'device-1', 'platform': 'web', 'locale': 'en'}),
    );

    final id = await _repository(adapter).register(
      token: 'token-1',
      platform: DevicePlatform.web,
      locale: DeviceLocale.en,
    );

    final request = adapter.requests.single;
    expect(id, 'device-1');
    expect(request.method, 'POST');
    expect(request.uri.path, '/api/v1/devices');
    expect(request.data, {
      'token': 'token-1',
      'platform': 'web',
      'locale': 'en',
    });
  });

  test('deletes the device', () async {
    final adapter = RecordingAdapter(status: _noContentStatus, body: '');

    await _repository(adapter).delete('device-1');

    expect(adapter.requests.single.method, 'DELETE');
    expect(adapter.requests.single.uri.path, '/api/v1/devices/device-1');
  });

  test('maps failures to ApiException', () async {
    final repository = _repository(RecordingAdapter(status: _notFoundStatus));

    await expectLater(
      repository.delete('device-1'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.failure,
          'failure',
          ApiFailure.notFound,
        ),
      ),
    );
    await expectLater(
      repository.register(
        token: 'token-1',
        platform: DevicePlatform.web,
        locale: DeviceLocale.en,
      ),
      throwsA(isA<ApiException>()),
    );
  });
}
