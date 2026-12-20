import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

Future<bool> confirmDelete(BuildContext context, String message) {
  return confirmAction(
    context,
    message: message,
    confirmLabel: AppLocalizations.of(context).delete,
  );
}

Future<bool> confirmAction(
  BuildContext context, {
  required String message,
  required String confirmLabel,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
