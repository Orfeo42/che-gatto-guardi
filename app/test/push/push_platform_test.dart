import 'package:che_gatto_guardi/push/push_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  test('the app starts also when the notifications do not', () async {
    final failure = PlatformException(code: 'invalid_icon');
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async => throw failure);
    final reported = <FlutterErrorDetails>[];
    final onError = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = onError);

    final push = await createPushPlatform();

    expect(push.notifications.supported, isFalse);
    expect(
      reported.single.exception,
      isA<PlatformException>().having((e) => e.code, 'code', failure.code),
    );
  });
}
