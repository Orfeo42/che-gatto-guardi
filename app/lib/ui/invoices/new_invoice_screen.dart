import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/invoice_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/date_time_format.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import 'invoice_paths.dart';
import 'invoice_step_page.dart';
import 'new_invoice_view_model.dart';

class NewInvoiceScreen extends StatefulWidget {
  const NewInvoiceScreen({super.key, required this.invoices});

  final InvoiceRepository invoices;

  @override
  State<NewInvoiceScreen> createState() => _NewInvoiceScreenState();
}

class _NewInvoiceScreenState extends State<NewInvoiceScreen> {
  late final NewInvoiceViewModel _viewModel = NewInvoiceViewModel(
    widget.invoices,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _open(String customerId) async {
    final invoice = await context.push<Invoice>(
      billableCustomerPath(customerId),
    );
    if (!mounted) {
      return;
    }
    if (invoice != null) {
      Navigator.of(context).pop(invoice);
      return;
    }
    await _viewModel.refresh();
    final failure = _viewModel.reloadFailure;
    if (mounted && failure != null) {
      showFailure(context, failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => InvoiceStepPage(
        title: l10n.invoiceNew,
        subtitle: l10n.invoiceBillableCustomers,
        body: _buildBody(context, l10n),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    return switch (_viewModel.status) {
      LoadStatus.loading => const Center(child: CircularProgressIndicator()),
      LoadStatus.error => LoadErrorView(
        failure: _viewModel.failure,
        onRetry: _viewModel.load,
      ),
      LoadStatus.loaded =>
        _viewModel.customers.isEmpty
            ? Center(child: Text(l10n.invoiceNothingToBill))
            : ListView(
                padding: const EdgeInsets.symmetric(horizontal: pagePadding),
                children: [
                  for (final customer in _viewModel.customers)
                    _buildCustomer(context, l10n, customer),
                ],
              ),
    };
  }

  Widget _buildCustomer(
    BuildContext context,
    AppLocalizations l10n,
    BillableCustomer customer,
  ) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final total = customer.total;
    final grey = theme.colorScheme.onSurfaceVariant;
    return Card.filled(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: Text(
          customer.customerName,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(customer.dogNames.join(', ')),
            Text(
              _summary(l10n, locale, customer),
              style: theme.textTheme.bodySmall?.copyWith(color: grey),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            if (total != null)
              Text(
                formatMoney(
                  locale,
                  Money(
                    amountMinor: total.amountMinor,
                    currency: total.currency,
                  ),
                ),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: () => _open(customer.customerId),
      ),
    );
  }

  String _summary(
    AppLocalizations l10n,
    String locale,
    BillableCustomer customer,
  ) {
    final first = formatShortDay(
      locale,
      DateTime.parse(customer.firstServiceDate),
      today: DateTime.now(),
    );
    final sameDay = customer.firstServiceDate == customer.lastServiceDate;
    return [
      l10n.invoiceAppointmentCount(customer.appointmentCount),
      sameDay ? first : l10n.invoiceSince(first),
    ].join(', ');
  }
}
