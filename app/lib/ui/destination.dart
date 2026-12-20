import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

enum Destination {
  agenda('/agenda', Icons.calendar_month),
  customers('/customers', Icons.people),
  services('/services', Icons.pets),
  invoices('/invoices', Icons.receipt_long);

  const Destination(this.path, this.icon);

  final String path;
  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    Destination.agenda => l10n.destinationAgenda,
    Destination.customers => l10n.destinationCustomers,
    Destination.services => l10n.destinationServices,
    Destination.invoices => l10n.destinationInvoices,
  };
}
