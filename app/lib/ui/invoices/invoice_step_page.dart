import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/layout.dart';

class InvoiceStepPage extends StatelessWidget {
  const InvoiceStepPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.body,
    this.footer,
    this.canLeave = true,
  });

  final String title;
  final String subtitle;
  final Widget body;
  final Widget? footer;
  final bool canLeave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: canLeave,
      child: Material(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: contentMaxWidth),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(pagePadding),
                  child: Row(
                    spacing: gap,
                    children: [
                      IconButton(
                        tooltip: l10n.back,
                        onPressed: canLeave ? context.pop : null,
                        icon: const Icon(Icons.arrow_back),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                title,
                                style: theme.textTheme.headlineSmall,
                              ),
                            ),
                            Text(
                              subtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: body),
                ?footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
