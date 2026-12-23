import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'data/address_repository.dart';
import 'data/appointment_repository.dart';
import 'data/customer_repository.dart';
import 'data/dog_repository.dart';
import 'data/invoice_repository.dart';
import 'data/price_repository.dart';
import 'data/repositories.dart';
import 'data/service_repository.dart';
import 'data/settings_repository.dart';
import 'data/user_repository.dart';
import 'ui/app.dart';
import 'ui/shell/shell_view_model.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  final dio = Dio(BaseOptions(baseUrl: apiBaseUrl));
  final users = ApiUserRepository(UsersClient(dio));
  final settings = ApiSettingsRepository(SettingsClient(dio));
  final shellViewModel = ShellViewModel(users, settings);
  final repositories = Repositories(
    customers: ApiCustomerRepository(CustomersClient(dio)),
    addresses: ApiAddressRepository(AddressesClient(dio)),
    dogs: ApiDogRepository(DogsClient(dio), Uri.base.resolve(apiBaseUrl)),
    services: ApiServiceRepository(ServicesClient(dio)),
    prices: ApiPriceRepository(PricesClient(dio)),
    appointments: ApiAppointmentRepository(AppointmentsClient(dio)),
    invoices: ApiInvoiceRepository(InvoicesClient(dio)),
    users: users,
    settings: settings,
  );
  unawaited(shellViewModel.load());
  runApp(App(shellViewModel: shellViewModel, repositories: repositories));
}
