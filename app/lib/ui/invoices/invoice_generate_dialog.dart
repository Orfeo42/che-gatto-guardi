import 'dart:async';

import 'package:cgg_api/generated/exports.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../../data/customer_repository.dart';
import '../../data/invoice_repository.dart';
import '../../l10n/app_localizations.dart';
import '../core/date_picker.dart';
import '../core/date_time_format.dart';
import '../core/failure_message.dart';
import '../core/layout.dart';
import '../customers/customer_picker_dialog.dart';
import 'invoice_generate_view_model.dart';

Future<Invoice?> showInvoiceGenerateDialog(
  BuildContext context, {
  required InvoiceRepository invoices,
  required CustomerRepository customers,
}) {
  return showDialog<Invoice>(
    context: context,
    builder: (context) =>
        _InvoiceGenerateDialog(invoices: invoices, customers: customers),
  );
}

class _InvoiceGenerateDialog extends StatefulWidget {
  const _InvoiceGenerateDialog({
    required this.invoices,
    required this.customers,
  });

  final InvoiceRepository invoices;
  final CustomerRepository customers;

  @override
  State<_InvoiceGenerateDialog> createState() => _InvoiceGenerateDialogState();
}

class _InvoiceGenerateDialogState extends State<_InvoiceGenerateDialog> {
  late final InvoiceGenerateViewModel _viewModel = InvoiceGenerateViewModel(
    widget.invoices,
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _pickCustomer() async {
    final customer = await showCustomerPicker(
      context,
      customers: widget.customers,
    );
    if (customer != null) {
      _viewModel.setCustomer(customer);
    }
  }

  Future<void> _pickDate(DateTime initial, bool isFrom) async {
    final picked = await pickDate(context, initial);
    if (picked == null) {
      return;
    }
    if (isFrom) {
      _viewModel.setRangeFrom(picked);
    } else {
      _viewModel.setRangeTo(picked);
    }
  }

  Future<void> _generate() async {
    final invoice = await _viewModel.generate();
    if (invoice != null && mounted) {
      Navigator.pop(context, invoice);
    }
  }

  String _errorText(AppLocalizations l10n, ApiException error) {
    final detail = error.detail;
    final message = switch (error.failure) {
      ApiFailure.invalid => l10n.invoiceGenerateInvalid,
      ApiFailure.conflict => l10n.invoiceGenerateConflict,
      _ => error.failure.message(l10n),
    };
    return error.failure == ApiFailure.invalid && detail != null
        ? '$message\n$detail'
        : message;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final error = _viewModel.error;
        return AlertDialog(
          title: Text(l10n.invoiceNew),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person),
                  title: Text(
                    _viewModel.customer?.name ?? l10n.invoiceChooseCustomer,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickCustomer,
                ),
                const SizedBox(height: gap),
                SegmentedButton<PeriodMode>(
                  segments: [
                    ButtonSegment(
                      value: PeriodMode.month,
                      label: Text(l10n.invoicePeriodMonth),
                    ),
                    ButtonSegment(
                      value: PeriodMode.range,
                      label: Text(l10n.invoicePeriodRange),
                    ),
                  ],
                  selected: {_viewModel.mode},
                  onSelectionChanged: (selection) =>
                      _viewModel.setMode(selection.single),
                ),
                const SizedBox(height: gap),
                if (_viewModel.mode == PeriodMode.month)
                  Row(
                    children: [
                      IconButton(
                        tooltip: l10n.agendaPrevious,
                        onPressed: _viewModel.previousMonth,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          DateFormat.yMMMM(locale).format(_viewModel.month),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.agendaNext,
                        onPressed: _viewModel.nextMonth,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  )
                else
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickDate(_viewModel.periodFrom, true),
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                          '${l10n.agendaRangeFrom} '
                          '${formatDay(locale, _viewModel.periodFrom)}',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickDate(_viewModel.periodTo, false),
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                          '${l10n.agendaRangeTo} '
                          '${formatDay(locale, _viewModel.periodTo)}',
                        ),
                      ),
                    ],
                  ),
                if (_viewModel.periodInverted) ...[
                  const SizedBox(height: gap),
                  Text(
                    l10n.invoiceRangeInverted,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: gap),
                  Text(
                    _errorText(l10n, error),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: _viewModel.canGenerate ? _generate : null,
              child: Text(l10n.invoiceGenerate),
            ),
          ],
        );
      },
    );
  }
}
