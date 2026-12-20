import 'package:go_router/go_router.dart';

import 'destination.dart';
import 'placeholder_page.dart';
import 'shell/shell_screen.dart';
import 'shell/shell_view_model.dart';

GoRouter buildRouter(ShellViewModel shellViewModel) {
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
                  builder: (context, state) =>
                      PlaceholderPage(destination: destination),
                ),
              ],
            ),
        ],
      ),
    ],
  );
}
