import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/dog_repository.dart';
import '../../data/invoice_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/confirm_dialog.dart';
import '../core/date_time_format.dart';
import '../core/layout.dart';
import '../core/load_status.dart';
import '../core/money.dart';
import '../core/page_body.dart';
import '../services/pricing_info_icon.dart';
import '../services/service_pricing_label.dart';
import 'invoice_detail_view_model.dart';
import 'invoice_discount_dialogs.dart';
import 'invoice_failure.dart';
import 'invoice_period.dart';
import 'invoice_status_label.dart';

class InvoiceDetailScreen extends StatefulWidget {
  const InvoiceDetailScreen({
    super.key,
    required this.invoiceId,
    required this.invoices,
    required this.customers,
    required this.dogs,
  });

  final String invoiceId;
  final InvoiceRepository invoices;
  final CustomerRepository customers;
  final DogRepository dogs;

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  late final InvoiceDetailViewModel _viewModel = InvoiceDetailViewModel(
    widget.invoiceId,
    widget.invoices,
    widget.customers,
    widget.dogs,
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

  Future<bool> _run(
    Future<void> Function() action, {
    String? invalidMessage,
    String? conflictMessage,
  }) async {
    try {
      await action();
      return true;
    } on ApiException catch (error) {
      if (mounted) {
        showInvoiceFailure(
          context,
          error,
          invalidMessage: invalidMessage,
          conflictMessage:
              conflictMessage ?? AppLocalizations.of(context).invoiceNotDraft,
        );
      }
      if (error.failure == ApiFailure.conflict) {
        await _viewModel.load();
      }
      return false;
    }
  }

  Future<void> _editRowDiscount(InvoiceRow row) async {
    final amountMinor = await showRowDiscountDialog(context, row);
    if (amountMinor == null || !mounted) {
      return;
    }
    await _run(
      () => _viewModel.setRowDiscount(row.id, amountMinor),
      invalidMessage: AppLocalizations.of(context).invoiceUpdateInvalid,
    );
  }

  Future<void> _removeRow(InvoiceRow row) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmAction(
      context,
      message: l10n.invoiceRemoveRowConfirm,
      confirmLabel: l10n.invoiceRemoveRow,
    );
    if (confirmed) {
      await _run(
        () => _viewModel.removeRow(row.id),
        conflictMessage: l10n.invoiceRowConflict,
      );
    }
  }

  Future<void> _editGlobalDiscount() async {
    final input = await showGlobalDiscountDialog(context, _viewModel.invoice!);
    if (input == null || !mounted) {
      return;
    }
    await _run(
      () => _viewModel.updateGlobalDiscount(input),
      invalidMessage: AppLocalizations.of(context).invoiceUpdateInvalid,
    );
  }

  Future<void> _confirmAndRun(
    Future<void> Function() action, {
    required String message,
    required String confirmLabel,
  }) async {
    final confirmed = await confirmAction(
      context,
      message: message,
      confirmLabel: confirmLabel,
    );
    if (confirmed) {
      await _run(action);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmDelete(context, l10n.invoiceDeleteConfirm);
    if (!confirmed) {
      return;
    }
    final deleted = await _run(_viewModel.delete);
    if (deleted && mounted) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => switch (_viewModel.status) {
        LoadStatus.loading => const Center(child: CircularProgressIndicator()),
        LoadStatus.error => LoadErrorView(
          failure: _viewModel.failure,
          onRetry: _viewModel.load,
        ),
        LoadStatus.loaded => _buildLoaded(context),
      },
    );
  }

  Widget _buildLoaded(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final textTheme = Theme.of(context).textTheme;
    final invoice = _viewModel.invoice!;
    final sentAt = invoice.sentAt;
    final paidAt = invoice.paidAt;
    final discount = invoice.discount;
    final discountMinor =
        invoice.subtotal.amountMinor - invoice.total.amountMinor;
    final reason = invoice.discountReason;
    final busy = _viewModel.isBusy;
    return PageBody(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: l10n.back,
              onPressed: context.pop,
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                _viewModel.customerName,
                style: textTheme.headlineSmall,
              ),
            ),
            InvoiceStatusChip(status: invoice.status),
          ],
        ),
        ListTile(
          leading: const Icon(Icons.date_range),
          title: Text(
            formatInvoicePeriod(locale, invoice.periodFrom, invoice.periodTo),
          ),
          subtitle: Text(
            [
              l10n.invoiceCreatedOn(
                formatDay(locale, invoice.createdAt.toLocal()),
              ),
              if (sentAt != null)
                l10n.invoiceSentOn(formatDay(locale, sentAt.toLocal())),
              if (paidAt != null)
                l10n.invoicePaidOn(formatDay(locale, paidAt.toLocal())),
            ].join(' · '),
          ),
        ),
        const SizedBox(height: gap),
        Text(l10n.invoiceRows, style: textTheme.titleLarge),
        for (final row in invoice.rows) _buildRow(l10n, locale, row),
        if (_viewModel.isDraft && !_viewModel.canRemoveRow)
          Text(l10n.invoiceLastRowHint),
        const SizedBox(height: sectionGap),
        _buildTotal(locale, l10n.invoiceSubtotal, invoice.subtotal),
        if (discount != null)
          _buildTotal(
            locale,
            switch (discount) {
              PercentDiscount(:final basisPoints) =>
                l10n.invoiceDiscountPercentLine(
                  formatPercent(locale, basisPoints),
                ),
              AmountDiscount() => l10n.invoiceDiscount,
            },
            Money(amountMinor: discountMinor, currency: invoice.total.currency),
          ),
        if (reason != null && reason.isNotEmpty)
          Text(l10n.invoiceDiscountReason(reason)),
        _buildTotal(
          locale,
          l10n.invoiceTotal,
          invoice.total,
          style: textTheme.titleLarge,
        ),
        const SizedBox(height: sectionGap),
        Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            if (invoice.status == InvoiceStatus.draft) ...[
              FilledButton(
                onPressed: busy
                    ? null
                    : () => _confirmAndRun(
                        _viewModel.send,
                        message: l10n.invoiceSendConfirm,
                        confirmLabel: l10n.invoiceSend,
                      ),
                child: Text(l10n.invoiceSend),
              ),
              OutlinedButton(
                onPressed: busy ? null : _editGlobalDiscount,
                child: Text(l10n.invoiceGlobalDiscount),
              ),
              OutlinedButton(
                onPressed: busy ? null : _delete,
                child: Text(l10n.invoiceDelete),
              ),
            ],
            if (invoice.status == InvoiceStatus.sent)
              FilledButton(
                onPressed: busy
                    ? null
                    : () => _confirmAndRun(
                        _viewModel.pay,
                        message: l10n.invoicePayConfirm,
                        confirmLabel: l10n.invoicePay,
                      ),
                child: Text(l10n.invoicePay),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildTotal(
    String locale,
    String label,
    Money amount, {
    TextStyle? style,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: gap),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(formatMoney(locale, amount), style: style),
        ],
      ),
    );
  }

  Widget _buildRow(AppLocalizations l10n, String locale, InvoiceRow row) {
    final discount = row.discount;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(row.serviceName),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${formatDisplayDate(locale, row.serviceDate)} · '
            '${_viewModel.dogName(row.dogId)}',
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: gap,
            children: [
              Text(
                l10n.invoiceRowQuantity(
                  formatQuantity(locale, row.qty.value),
                  row.pricing.label(l10n),
                  formatMoney(locale, row.unitPrice),
                ),
              ),
              PricingInfoIcon(pricing: row.pricing),
            ],
          ),
          Text(switch (row.priceSource) {
            PriceSource.override => l10n.invoicePriceSourceOverride,
            PriceSource.list => l10n.invoicePriceSourceList,
          }),
          if (discount != null && discount.amountMinor > 0)
            Text(
              l10n.appointmentDiscountLine(
                formatMoney(
                  locale,
                  Money(
                    amountMinor: discount.amountMinor,
                    currency: discount.currency,
                  ),
                ),
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(formatMoney(locale, row.amount)),
          if (_viewModel.isDraft) ...[
            IconButton(
              tooltip: l10n.invoiceEditRowDiscount,
              onPressed: _viewModel.isBusy ? null : () => _editRowDiscount(row),
              icon: const Icon(Icons.edit),
            ),
            IconButton(
              tooltip: l10n.invoiceRemoveRow,
              onPressed: _viewModel.canRemoveRow && !_viewModel.isBusy
                  ? () => _removeRow(row)
                  : null,
              icon: const Icon(Icons.delete),
            ),
          ],
        ],
      ),
    );
  }
}
