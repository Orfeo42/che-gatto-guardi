enum PushPermission { granted, denied, undetermined }

/// The notifications of the platform the app runs on.
abstract class DeviceNotifications {
  bool get supported;
  Future<PushPermission> permission();

  /// Asks the user: call it only from a tap.
  Future<PushPermission> requestPermission();

  /// The appointment of the notification that started the app, if any.
  Future<String?> launchAppointmentId();

  /// Appointments whose notification was tapped while the app was running.
  Stream<String> get opened;

  /// Appointments a notification button was pressed for.
  Stream<String> get changed;
}

class UnsupportedNotifications implements DeviceNotifications {
  const UnsupportedNotifications();

  @override
  bool get supported => false;

  @override
  Future<PushPermission> permission() async => PushPermission.undetermined;

  @override
  Future<PushPermission> requestPermission() async =>
      PushPermission.undetermined;

  @override
  Future<String?> launchAppointmentId() async => null;

  @override
  Stream<String> get opened => const Stream.empty();

  @override
  Stream<String> get changed => const Stream.empty();
}
