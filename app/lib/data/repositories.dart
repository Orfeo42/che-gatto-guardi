import 'address_repository.dart';
import 'appointment_repository.dart';
import 'customer_repository.dart';
import 'data_changes.dart';
import 'dog_repository.dart';
import 'invoice_repository.dart';
import 'price_repository.dart';
import 'service_repository.dart';
import 'session_edits.dart';
import 'settings_repository.dart';
import 'user_repository.dart';

class Repositories {
  const Repositories({
    required this.edits,
    required this.dataChanges,
    required this.customers,
    required this.addresses,
    required this.dogs,
    required this.services,
    required this.prices,
    required this.appointments,
    required this.invoices,
    required this.users,
    required this.settings,
  });

  final CustomerRepository customers;
  final AddressRepository addresses;
  final DogRepository dogs;
  final ServiceRepository services;
  final PriceRepository prices;
  final AppointmentRepository appointments;
  final InvoiceRepository invoices;
  final UserRepository users;
  final SettingsRepository settings;

  /// Where screens keep unsaved values across a login.
  final SessionEdits edits;

  /// Where the writes are announced.
  final DataChanges dataChanges;
}
