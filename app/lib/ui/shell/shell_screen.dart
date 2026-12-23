import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../destination.dart';
import '../notifications/notifications_button.dart';
import '../notifications/notifications_view_model.dart';
import 'shell_view_model.dart';

const double navigationRailBreakpoint = 720;
const double progressIndicatorSize = 20;
const double progressIndicatorStrokeWidth = 2;
const double appBarEndPadding = 16;

class ShellScreen extends StatelessWidget {
  const ShellScreen({
    super.key,
    required this.viewModel,
    required this.notifications,
    required this.navigationShell,
  });

  final ShellViewModel viewModel;
  final NotificationsViewModel notifications;
  final StatefulNavigationShell navigationShell;

  void _retry() {
    unawaited(viewModel.load());
    unawaited(notifications.load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= navigationRailBreakpoint;
    final body = Column(
      children: [
        ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            if (viewModel.status != ShellStatus.error) {
              return const SizedBox.shrink();
            }
            return MaterialBanner(
              content: Text(l10n.loadAppError),
              actions: [TextButton(onPressed: _retry, child: Text(l10n.retry))],
            );
          },
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => viewModel.status == ShellStatus.loaded
                ? navigationShell
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          NotificationsButton(viewModel: notifications),
          ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) => switch (viewModel.status) {
              ShellStatus.loading => const SizedBox(
                width: progressIndicatorSize,
                height: progressIndicatorSize,
                child: CircularProgressIndicator(
                  strokeWidth: progressIndicatorStrokeWidth,
                ),
              ),
              ShellStatus.loaded => Text(viewModel.userName),
              ShellStatus.error => const SizedBox.shrink(),
            },
          ),
          const SizedBox(width: appBarEndPadding),
        ],
      ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: navigationShell.goBranch,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final destination in Destination.values)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        label: Text(destination.label(l10n)),
                      ),
                  ],
                ),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: navigationShell.goBranch,
              destinations: [
                for (final destination in Destination.values)
                  NavigationDestination(
                    icon: Icon(destination.icon),
                    label: destination.label(l10n),
                  ),
              ],
            ),
    );
  }
}
