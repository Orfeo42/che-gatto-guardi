import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:dio/dio.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'data/address_repository.dart';
import 'data/appointment_repository.dart';
import 'data/customer_repository.dart';
import 'data/device_repository.dart';
import 'data/dog_repository.dart';
import 'data/invoice_repository.dart';
import 'data/price_repository.dart';
import 'data/repositories.dart';
import 'data/service_repository.dart';
import 'data/settings_repository.dart';
import 'data/timed_dio.dart';
import 'data/user_repository.dart';
import 'locale.dart';
import 'push/device_registration.dart';
import 'push/device_store.dart';
import 'push/firebase_push_messaging.dart';
import 'push/push_platform.dart';
import 'ui/app.dart';
import 'ui/notifications/notifications_view_model.dart';
import 'ui/shell/shell_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  sessionEnd.restoreLocation();
  // Every pushed screen has its own path, so a reload can return to it.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  GoogleFonts.config.allowRuntimeFetching = false;
  // Without a time limit, which a photo upload could exceed.
  final dio = Dio(BaseOptions(baseUrl: apiBaseUrl))
    ..interceptors.add(sessionEnd);
  final users = ApiUserRepository(UsersClient(dio));
  final settings = ApiSettingsRepository(SettingsClient(dio));
  final push = await createPushPlatform();
  final notificationsViewModel = NotificationsViewModel(
    settings,
    push.notifications,
    DeviceRegistration(
      messaging: FirebasePushMessaging(
        const PluginFirebaseGateway(),
        push.platform,
        worker: push.worker,
      ),
      devices: ApiDeviceRepository(DevicesClient(createTimedDio(apiBaseUrl))),
      store: PreferencesDeviceStore(SharedPreferencesAsync()),
      platform: push.platform,
      locale: () => resolveDeviceLocale(
        WidgetsBinding.instance.platformDispatcher.locales,
      ),
    ),
  );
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
  unawaited(notificationsViewModel.load());
  runApp(
    App(
      shellViewModel: shellViewModel,
      notificationsViewModel: notificationsViewModel,
      notifications: push.notifications,
      repositories: repositories,
    ),
  );
}
