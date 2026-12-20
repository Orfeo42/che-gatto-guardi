import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

extension InvoiceStatusLabel on InvoiceStatus {
  String label(AppLocalizations l10n) => switch (this) {
    InvoiceStatus.draft => l10n.invoiceStatusDraft,
    InvoiceStatus.sent => l10n.invoiceStatusSent,
    InvoiceStatus.paid => l10n.invoiceStatusPaid,
  };
}

class InvoiceStatusChip extends StatelessWidget {
  const InvoiceStatusChip({super.key, required this.status});

  final InvoiceStatus status;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(status.label(AppLocalizations.of(context))),
      visualDensity: VisualDensity.compact,
    );
  }
}
