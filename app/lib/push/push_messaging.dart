import 'package:cgg_api/generated/exports.dart';

class PushException implements Exception {
  const PushException(this.cause);

  final Object cause;

  @override
  String toString() => 'PushException: $cause';
}

/// This browser has no push subscription, so nothing can reach it.
class PushNotSubscribedException extends PushException {
  const PushNotSubscribedException(super.cause);
}

/// The service that delivers push messages to this device.
abstract class PushMessaging {
  /// Returns the token the server uses to reach this device.
  Future<String> register(PushSettings settings);
  Future<void> unregister(PushSettings settings);

  /// The tokens received from now on, also by [register]. It can be listened to
  /// before registering.
  Stream<String> get tokens;
}
