import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/customer_repository.dart';
import '../../data/invoice_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import '../customers/customer_picker_dialog.dart';
import 'invoice_generate_dialog.dart';
import 'invoice_list_view_model.dart';
import 'invoice_paths.dart';
import 'invoice_period.dart';
import 'invoice_status_label.dart';

class InvoiceListScreen extends StatefulWidget {
  const InvoiceListScreen({
    super.key,
    required this.invoices,
    required this.customers,
  });

  final InvoiceRepository invoices;
  final CustomerRepository customers;

  @override
  State<InvoiceListScreen> createState() => _InvoiceListScreenState();
}

class _InvoiceListScreenState extends State<InvoiceListScreen> {
  late final InvoiceListViewModel _viewModel = InvoiceListViewModel(
    widget.invoices,
    widget.customers,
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

  Future<void> _open(String path) async {
    await context.push(path);
    if (!mounted) {
      return;
    }
    await _viewModel.refresh();
    final failure = _viewModel.reloadFailure;
    if (mounted && failure != null) {
      showFailure(context, failure);
    }
  }

  Future<void> _generate() async {
    final invoice = await showInvoiceGenerateDialog(
      context,
      invoices: widget.invoices,
      customers: widget.customers,
    );
    if (invoice != null && mounted) {
      await _open(invoicePath(invoice.id));
    }
  }

  Future<void> _pickCustomer() async {
    final customer = await showCustomerPicker(
      context,
      customers: widget.customers,
    );
    if (customer != null) {
      await _viewModel.setCustomerFilter(customer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.invoiceNew,
        onPressed: _generate,
        child: const Icon(Icons.add),
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => Material(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: contentMaxWidth),
              child: Column(
                children: [
                  _buildFilters(l10n),
                  Expanded(child: _buildBody(context, l10n)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters(AppLocalizations l10n) {
    final customer = _viewModel.customerFilter;
    return Padding(
      padding: const EdgeInsets.all(pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              ChoiceChip(
                label: Text(l10n.invoiceFilterAll),
                selected: _viewModel.statusFilter == null,
                onSelected: (_) => unawaited(_viewModel.setStatusFilter(null)),
              ),
              for (final status in InvoiceStatus.values)
                ChoiceChip(
                  label: Text(status.label(l10n)),
                  selected: _viewModel.statusFilter == status,
                  onSelected: (_) =>
                      unawaited(_viewModel.setStatusFilter(status)),
                ),
            ],
          ),
          const SizedBox(height: gap),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickCustomer,
                  icon: const Icon(Icons.person),
                  label: Text(
                    customer?.name ?? l10n.invoiceCustomer,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (customer != null)
                IconButton(
                  tooltip: l10n.invoiceClearCustomer,
                  onPressed: () =>
                      unawaited(_viewModel.setCustomerFilter(null)),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    final locale = Localizations.localeOf(context).toString();
    return switch (_viewModel.status) {
      LoadStatus.loading => const Center(child: CircularProgressIndicator()),
      LoadStatus.error => LoadErrorView(
        failure: _viewModel.failure,
        onRetry: _viewModel.load,
      ),
      LoadStatus.loaded =>
        _viewModel.invoices.isEmpty
            ? Center(child: Text(l10n.invoicesEmpty))
            : ListView(
                padding: const EdgeInsets.only(bottom: fabClearance),
                children: [
                  for (final invoice in _viewModel.invoices)
                    ListTile(
                      title: Text(_viewModel.customerName(invoice.customerId)),
                      subtitle: Text(
                        formatInvoicePeriod(
                          locale,
                          invoice.periodFrom,
                          invoice.periodTo,
                        ),
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatMoney(locale, invoice.total)),
                          InvoiceStatusChip(status: invoice.status),
                        ],
                      ),
                      onTap: () => _open(invoicePath(invoice.id)),
                    ),
                ],
              ),
    };
  }
}
