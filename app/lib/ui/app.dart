import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repositories.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'shell/shell_view_model.dart';

const seedColor = Colors.teal;

class App extends StatefulWidget {
  const App({
    super.key,
    required this.shellViewModel,
    required this.repositories,
  });

  final ShellViewModel shellViewModel;
  final Repositories repositories;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final GoRouter _router = buildRouter(
    widget.shellViewModel,
    widget.repositories,
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: seedColor)),
      routerConfig: _router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: const [Locale('it'), Locale('en')],
    );
  }
}
