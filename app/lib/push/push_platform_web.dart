import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/widgets.dart';

import '../config.dart';
import 'push_platform.dart';
import 'web/web_notifications.dart';
import 'web/worker_protocol.dart';

Future<PushPlatform> createPushPlatform() async => PushPlatform(
  DevicePlatform.web,
  WebNotifications(),
  worker: WebPushWorker(
    localizedWorkerPath(
      page: Uri.base,
      apiBaseUrl: apiBaseUrl,
      locales: WidgetsBinding.instance.platformDispatcher.locales,
    ),
  ),
);
