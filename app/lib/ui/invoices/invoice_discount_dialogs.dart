import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/form_dialog.dart';
import '../core/limits.dart';
import '../core/money.dart';
import '../core/validators.dart';
import 'invoice_discount.dart';

Future<int?> showRowDiscountDialog(BuildContext context, InvoiceRow row) {
  return showDialog<int>(
    context: context,
    builder: (context) => _RowDiscountDialog(row: row),
  );
}

Future<InvoiceUpdateInput?> showGlobalDiscountDialog(
  BuildContext context,
  Invoice invoice,
) {
  return showDialog<InvoiceUpdateInput>(
    context: context,
    builder: (context) => _GlobalDiscountDialog(invoice: invoice),
  );
}

class _RowDiscountDialog extends StatefulWidget {
  const _RowDiscountDialog({required this.row});

  final InvoiceRow row;

  @override
  State<_RowDiscountDialog> createState() => _RowDiscountDialogState();
}

class _RowDiscountDialogState extends State<_RowDiscountDialog> {
  late final _amount = TextEditingController(
    text: formatAmountInput(
      Localizations.localeOf(context).toString(),
      widget.row.discount?.amountMinor ?? 0,
    ),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final currency = widget.row.amount.currency;
    final grossMinor =
        widget.row.amount.amountMinor + (widget.row.discount?.amountMinor ?? 0);
    return FormDialog(
      title: l10n.invoiceEditRowDiscount,
      onSave: () => Navigator.pop(context, parseAmountMinor(_amount.text)),
      fields: [
        TextFormField(
          controller: _amount,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.appointmentDiscountField,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            suffixText: currencySymbol(locale, currency),
          ),
          validator: (value) {
            final parsed = parseAmountMinor(value ?? '');
            if (parsed == null) {
              return l10n.errorAmount;
            }
            if (parsed > grossMinor) {
              return l10n.errorDiscountTooHigh(
                formatMoney(
                  locale,
                  Money(amountMinor: grossMinor, currency: currency),
                ),
              );
            }
            return null;
          },
        ),
      ],
    );
  }
}

class _GlobalDiscountDialog extends StatefulWidget {
  const _GlobalDiscountDialog({required this.invoice});

  final Invoice invoice;

  @override
  State<_GlobalDiscountDialog> createState() => _GlobalDiscountDialogState();
}

class _GlobalDiscountDialogState extends State<_GlobalDiscountDialog> {
  late DiscountKind _kind = switch (widget.invoice.discount) {
    PercentDiscount() => DiscountKind.percent,
    AmountDiscount() => DiscountKind.amount,
    null => DiscountKind.none,
  };
  late final _value = TextEditingController(
    text: switch (widget.invoice.discount) {
      PercentDiscount(:final basisPoints) => formatAmountInput(
        Localizations.localeOf(context).toString(),
        basisPoints,
      ),
      AmountDiscount(:final amount) => formatAmountInput(
        Localizations.localeOf(context).toString(),
        amount.amountMinor,
      ),
      null => '',
    },
  );
  late final _reason = TextEditingController(
    text: widget.invoice.discountReason,
  );

  @override
  void dispose() {
    _value.dispose();
    _reason.dispose();
    super.dispose();
  }

  DiscountError? _error() => validateGlobalDiscount(
    kind: _kind,
    value: _value.text,
    reason: _reason.text,
    subtotalMinor: widget.invoice.subtotal.amountMinor,
  );

  String? _valueMessage(AppLocalizations l10n, String locale) {
    return switch (_error()) {
      DiscountError.invalidValue =>
        _kind == DiscountKind.percent ? l10n.errorPercent : l10n.errorAmount,
      DiscountError.percentOutOfRange => l10n.errorPercent,
      DiscountError.exceedsSubtotal => l10n.errorDiscountTooHigh(
        formatMoney(locale, widget.invoice.subtotal),
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final currency = widget.invoice.total.currency;
    return FormDialog(
      title: l10n.invoiceGlobalDiscount,
      onSave: () => Navigator.pop(
        context,
        buildGlobalDiscountUpdate(
          kind: _kind,
          value: _value.text,
          reason: _reason.text,
          currency: currency,
        ),
      ),
      fields: [
        DropdownButtonFormField<DiscountKind>(
          initialValue: _kind,
          isExpanded: true,
          items: [
            DropdownMenuItem(
              value: DiscountKind.none,
              child: Text(l10n.invoiceDiscountNone),
            ),
            DropdownMenuItem(
              value: DiscountKind.percent,
              child: Text(l10n.invoiceDiscountKindPercent),
            ),
            DropdownMenuItem(
              value: DiscountKind.amount,
              child: Text(l10n.invoiceDiscountKindAmount),
            ),
          ],
          onChanged: (value) => setState(() {
            final kind = value ?? _kind;
            if (kind != _kind) {
              _value.clear();
              if (kind == DiscountKind.none) {
                _reason.clear();
              }
            }
            _kind = kind;
          }),
        ),
        if (_kind != DiscountKind.none)
          TextFormField(
            key: ValueKey(_kind),
            controller: _value,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _kind == DiscountKind.percent
                  ? l10n.invoiceDiscountPercentField
                  : l10n.priceAmount,
              floatingLabelBehavior: FloatingLabelBehavior.always,
              suffixText: _kind == DiscountKind.percent
                  ? null
                  : currencySymbol(locale, currency),
            ),
            validator: (_) => _valueMessage(l10n, locale),
          ),
        TextFormField(
          controller: _reason,
          decoration: InputDecoration(
            labelText: l10n.invoiceDiscountReasonField,
          ),
          validator: (value) => _error() == DiscountError.reasonWithoutDiscount
              ? l10n.errorReasonNeedsDiscount
              : validateOptional(l10n, value, maxNotesLength),
        ),
      ],
    );
  }
}
