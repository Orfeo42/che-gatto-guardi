import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repositories.dart';
import '../l10n/app_localizations.dart';
import '../locale.dart';
import '../push/device_notifications.dart';
import 'agenda/agenda_paths.dart';
import 'core/app_theme.dart';
import 'notifications/notifications_view_model.dart';
import 'router.dart';
import 'shell/shell_view_model.dart';

class App extends StatefulWidget {
  const App({
    super.key,
    required this.shellViewModel,
    required this.notificationsViewModel,
    required this.notifications,
    required this.repositories,
  });

  final ShellViewModel shellViewModel;
  final NotificationsViewModel notificationsViewModel;
  final DeviceNotifications notifications;
  final Repositories repositories;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final GoRouter _router = buildRouter(
    shellViewModel: widget.shellViewModel,
    notificationsViewModel: widget.notificationsViewModel,
    repositories: widget.repositories,
    appointmentChanges: widget.notifications.changed,
  );
  late final StreamSubscription<String> _opened;

  @override
  void initState() {
    super.initState();
    _opened = widget.notifications.opened.listen(_openAppointment);
    unawaited(_openLaunchAppointment());
  }

  Future<void> _openLaunchAppointment() async {
    final id = await widget.notifications.launchAppointmentId();
    if (id != null && mounted) {
      _openAppointment(id);
    }
  }

  void _openAppointment(String id) => _router.go(appointmentPath(id));

  @override
  void dispose() {
    unawaited(_opened.cancel());
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      routerConfig: _router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: appLocales,
    );
  }
}
