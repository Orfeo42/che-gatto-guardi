import 'package:cgg_api/generated/exports.dart';

class PushException implements Exception {
  const PushException(this.cause);

  final Object cause;

  @override
  String toString() => 'PushException: $cause';
}

/// The service that delivers push messages to this device.
abstract class PushMessaging {
  /// Returns the token the server uses to reach this device.
  Future<String> register(PushSettings settings);
  Future<void> unregister(PushSettings settings);
  Stream<String> get tokens;
}
