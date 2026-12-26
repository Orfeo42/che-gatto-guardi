import 'package:cgg_api/generated/exports.dart';

import 'device_notifications.dart';
import 'firebase_push_messaging.dart';

export 'push_platform_io.dart'
    if (dart.library.js_interop) 'push_platform_web.dart';

class PushPlatform {
  const PushPlatform(this.platform, this.notifications, {this.worker});

  final DevicePlatform platform;
  final DeviceNotifications notifications;
  final PushWorker? worker;
}
