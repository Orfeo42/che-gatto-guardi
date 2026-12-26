import 'package:cgg_api/generated/exports.dart';
import 'package:flutter/widgets.dart';

import '../config.dart';
import '../locale.dart';
import 'push_platform.dart';
import 'web/web_notifications.dart';
import 'web/worker_protocol.dart';

Future<PushPlatform> createPushPlatform() async => PushPlatform(
  DevicePlatform.web,
  WebNotifications(),
  worker: WebPushWorker(
    workerPath(
      page: Uri.base,
      apiBaseUrl: apiBaseUrl,
      savingText: resolveLocalizations(
        WidgetsBinding.instance.platformDispatcher.locales,
      ).notificationsSaving,
    ),
  ),
);
