import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repositories.dart';
import 'agenda/agenda_paths.dart';
import 'agenda/agenda_screen.dart';
import 'agenda/appointment_detail_screen.dart';
import 'agenda/appointment_editor_screen.dart';
import 'customers/customer_detail_screen.dart';
import 'customers/customer_list_screen.dart';
import 'destination.dart';
import 'dogs/dog_detail_screen.dart';
import 'placeholder_page.dart';
import 'services/service_list_screen.dart';
import 'shell/shell_screen.dart';
import 'shell/shell_view_model.dart';

const customerIdParameter = 'customerId';
const dogIdParameter = 'dogId';

GoRouter buildRouter(ShellViewModel shellViewModel, Repositories repositories) {
  return GoRouter(
    initialLocation: Destination.agenda.path,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => ShellScreen(
          viewModel: shellViewModel,
          navigationShell: navigationShell,
        ),
        branches: [
          for (final destination in Destination.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: destination.path,
                  builder: (context, state) => switch (destination) {
                    Destination.agenda => AgendaScreen(
                      appointments: repositories.appointments,
                      services: repositories.services,
                      users: repositories.users,
                    ),
                    Destination.customers => CustomerListScreen(
                      repository: repositories.customers,
                    ),
                    Destination.services => ServiceListScreen(
                      repository: repositories.services,
                    ),
                    _ => PlaceholderPage(destination: destination),
                  },
                  routes: [
                    if (destination == Destination.agenda) ...[
                      GoRoute(
                        path: newSegment,
                        builder: (context, state) => AppointmentEditorScreen(
                          appointmentId: null,
                          appointments: repositories.appointments,
                          services: repositories.services,
                          users: repositories.users,
                          addresses: repositories.addresses,
                          customers: repositories.customers,
                          dogs: repositories.dogs,
                          currency: shellViewModel.currency,
                        ),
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
                                customers: repositories.customers,
                                dogs: repositories.dogs,
                                currency: shellViewModel.currency,
                              );
                            },
                          ),
                        ],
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
