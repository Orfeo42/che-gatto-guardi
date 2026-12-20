import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'destination.dart';

class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.destination});

  final Destination destination;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(destination.label(l10n), style: textTheme.headlineMedium),
          Text(l10n.comingSoon, style: textTheme.bodyLarge),
        ],
      ),
    );
  }
}
