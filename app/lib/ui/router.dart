import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repositories.dart';
import 'agenda/agenda_paths.dart';
import 'agenda/agenda_screen.dart';
import 'agenda/appointment_detail_screen.dart';
import 'agenda/appointment_editor_screen.dart';
import 'agenda/dog_picker_link.dart';
import 'agenda/dog_picker_screen.dart';
import 'core/reload_on_return.dart';
import 'customers/customer_detail_screen.dart';
import 'customers/customer_list_screen.dart';
import 'destination.dart';
import 'dogs/dog_detail_screen.dart';
import 'invoices/billable_appointments_screen.dart';
import 'invoices/invoice_detail_screen.dart';
import 'invoices/invoice_list_screen.dart';
import 'invoices/invoice_paths.dart';
import 'invoices/new_invoice_screen.dart';
import 'notifications/notifications_view_model.dart';
import 'services/service_list_screen.dart';
import 'shell/shell_screen.dart';
import 'shell/shell_view_model.dart';

const customerIdParameter = 'customerId';
const dogIdParameter = 'dogId';

GoRouter buildRouter({
  required ShellViewModel shellViewModel,
  required NotificationsViewModel notificationsViewModel,
  required Repositories repositories,
  required Stream<String> appointmentChanges,
}) {
  // Every pushed screen has its own path, so a reload can return to it.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final dogPicker = DogPickerLink();
  final agendaPages = PageObserver();
  GoRoute dogPickerRoute() => GoRoute(
    path: dogPickerSegment,
    redirect: (context, state) => dogPicker.editor == null
        ? appointmentEditorPath(state.pathParameters[appointmentIdParameter])
        : null,
    builder: (context, state) => DogPickerScreen(
      dogs: repositories.dogs,
      addresses: repositories.addresses,
      link: dogPicker,
    ),
  );
  return GoRouter(
    initialLocation: Destination.agenda.path,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => ShellScreen(
          viewModel: shellViewModel,
          notifications: notificationsViewModel,
          navigationShell: navigationShell,
        ),
        branches: [
          for (final destination in Destination.values)
            StatefulShellBranch(
              observers: [if (destination == Destination.agenda) agendaPages],
              routes: [
                GoRoute(
                  path: destination.path,
                  builder: (context, state) => switch (destination) {
                    Destination.agenda => AgendaScreen(
                      appointments: repositories.appointments,
                      services: repositories.services,
                      users: repositories.users,
                      changes: appointmentChanges,
                      edits: repositories.edits,
                      dataChanges: repositories.dataChanges,
                      pageObserver: agendaPages,
                    ),
                    Destination.customers => CustomerListScreen(
                      repository: repositories.customers,
                      dataChanges: repositories.dataChanges,
                    ),
                    Destination.services => ServiceListScreen(
                      repository: repositories.services,
                      currency: shellViewModel.currency,
                    ),
                    Destination.invoices => InvoiceListScreen(
                      invoices: repositories.invoices,
                      customers: repositories.customers,
                      edits: repositories.edits,
                      dataChanges: repositories.dataChanges,
                    ),
                  },
                  routes: [
                    if (destination == Destination.agenda) ...[
                      GoRoute(
                        path: newSegment,
                        builder: (context, state) => AppointmentEditorScreen(
                          appointmentId: null,
                          initialDate: initialDateOf(state.uri),
                          appointments: repositories.appointments,
                          services: repositories.services,
                          users: repositories.users,
                          addresses: repositories.addresses,
                          dogPicker: dogPicker,
                          currency: shellViewModel.currency,
                          edits: repositories.edits,
                          dataChanges: repositories.dataChanges,
                        ),
                        routes: [dogPickerRoute()],
                      ),
                      GoRoute(
                        path: ':$appointmentIdParameter',
                        builder: (context, state) {
                          final appointmentId =
                              state.pathParameters[appointmentIdParameter]!;
                          return AppointmentDetailScreen(
                            key: ValueKey(appointmentId),
                            appointmentId: appointmentId,
                            appointments: repositories.appointments,
                            services: repositories.services,
                            users: repositories.users,
                            changes: appointmentChanges,
                            dataChanges: repositories.dataChanges,
                            pageObserver: agendaPages,
                          );
                        },
                        routes: [
                          GoRoute(
                            path: editSegment,
                            builder: (context, state) {
                              final appointmentId =
                                  state.pathParameters[appointmentIdParameter]!;
                              return AppointmentEditorScreen(
                                key: ValueKey(appointmentId),
                                appointmentId: appointmentId,
                                appointments: repositories.appointments,
                                services: repositories.services,
                                users: repositories.users,
                                addresses: repositories.addresses,
                                dogPicker: dogPicker,
                                currency: shellViewModel.currency,
                                edits: repositories.edits,
                                dataChanges: repositories.dataChanges,
                              );
                            },
                            routes: [dogPickerRoute()],
                          ),
                        ],
                      ),
                    ],
                    if (destination == Destination.invoices) ...[
                      GoRoute(
                        path: newSegment,
                        builder: (context, state) =>
                            NewInvoiceScreen(invoices: repositories.invoices),
                        routes: [
                          GoRoute(
                            path: ':$customerIdParameter',
                            builder: (context, state) {
                              final customerId =
                                  state.pathParameters[customerIdParameter]!;
                              return BillableAppointmentsScreen(
                                key: ValueKey(customerId),
                                customerId: customerId,
                                invoices: repositories.invoices,
                                customers: repositories.customers,
                              );
                            },
                          ),
                        ],
                      ),
                      GoRoute(
                        path: ':$invoiceIdParameter',
                        builder: (context, state) {
                          final invoiceId =
                              state.pathParameters[invoiceIdParameter]!;
                          return InvoiceDetailScreen(
                            key: ValueKey(invoiceId),
                            invoiceId: invoiceId,
                            invoices: repositories.invoices,
                            customers: repositories.customers,
                            dogs: repositories.dogs,
                            dataChanges: repositories.dataChanges,
                          );
                        },
                      ),
                    ],
                    if (destination == Destination.customers)
                      GoRoute(
                        path: ':$customerIdParameter',
                        builder: (context, state) {
                          final customerId =
                              state.pathParameters[customerIdParameter]!;
                          return CustomerDetailScreen(
                            key: ValueKey(customerId),
                            customerId: customerId,
                            customers: repositories.customers,
                            addresses: repositories.addresses,
                            dogs: repositories.dogs,
                            dataChanges: repositories.dataChanges,
                          );
                        },
                        routes: [
                          GoRoute(
                            path: 'dogs/:$dogIdParameter',
                            builder: (context, state) {
                              final dogId =
                                  state.pathParameters[dogIdParameter]!;
                              return DogDetailScreen(
                                key: ValueKey(dogId),
                                dogId: dogId,
                                dogs: repositories.dogs,
                                prices: repositories.prices,
                                services: repositories.services,
                                currency: shellViewModel.currency,
                                dataChanges: repositories.dataChanges,
                              );
                            },
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    ],
  );
}
