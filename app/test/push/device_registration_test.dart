import 'package:cgg_api/generated/exports.dart';
import 'package:che_gatto_guardi/data/api_exception.dart';
import 'package:che_gatto_guardi/push/push_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_push.dart';

void main() {
  late FakePush push;

  setUp(() => push = FakePush());

  test('enabling registers the token with the device language', () async {
    push.locale = DeviceLocale.en;

    await push.registration.enable(pushSettings);

    expect(push.devices.registered, [
      (pushToken, DevicePlatform.web, DeviceLocale.en),
    ]);
    expect(push.store.stored, deviceId);
    expect(await push.registration.enabled(), isTrue);
  });

  test('a failed registration leaves notifications off', () async {
    push.devices.failure = ApiFailure.network;

    await expectLater(
      push.registration.enable(pushSettings),
      throwsA(isA<ApiException>()),
    );

    expect(await push.registration.enabled(), isFalse);
  });

  test('a new token is registered once', () async {
    await push.registration.enable(pushSettings);

    push.messaging.tokensController
      ..add(pushToken)
      ..add(refreshedToken);
    await pumpEventQueue();

    expect(push.devices.registered.map((device) => device.$1), [
      pushToken,
      refreshedToken,
    ]);
  });

  test('a new token that cannot be registered is ignored', () async {
    await push.registration.enable(pushSettings);
    push.devices.failure = ApiFailure.network;

    push.messaging.tokensController.add(refreshedToken);
    await pumpEventQueue();

    expect(push.store.stored, deviceId);
  });

  test('disabling removes the device and the token', () async {
    await push.registration.enable(pushSettings);

    await push.registration.disable(pushSettings);
    push.messaging.tokensController.add(refreshedToken);
    await pumpEventQueue();

    expect(push.devices.deleted, [deviceId]);
    expect(push.messaging.unregistrations, 1);
    expect(push.store.stored, isNull);
    expect(push.devices.registered, hasLength(1));
  });

  test('disabling accepts a device the server no longer knows', () async {
    push.store.stored = deviceId;
    push.devices.failure = ApiFailure.notFound;

    await push.registration.disable(pushSettings);

    expect(push.store.stored, isNull);
  });

  test('disabling fails when the server cannot remove the device', () async {
    await push.registration.enable(pushSettings);
    push.devices.failure = ApiFailure.network;

    await expectLater(
      push.registration.disable(pushSettings),
      throwsA(isA<ApiException>()),
    );
    push.devices.failure = null;
    push.messaging.tokensController.add(refreshedToken);
    await pumpEventQueue();

    expect(push.store.stored, deviceId);
    expect(push.messaging.unregistrations, 0);
    expect(push.devices.registered.last.$1, refreshedToken);
  });

  test('disabling reports the server even before registering again', () async {
    push.store.stored = deviceId;
    push.devices.failure = ApiFailure.network;

    await expectLater(
      push.registration.disable(pushSettings),
      throwsA(isA<ApiException>()),
    );

    expect(push.store.stored, deviceId);
  });

  test('disabling succeeds when only the token cannot be removed', () async {
    push.store.stored = deviceId;
    push.messaging.failing = true;

    await push.registration.disable(pushSettings);

    expect(push.store.stored, isNull);
  });

  test('a failure of the push service is reported', () {
    push.messaging.failing = true;

    expect(
      push.registration.enable(pushSettings),
      throwsA(isA<PushException>()),
    );
  });
}
