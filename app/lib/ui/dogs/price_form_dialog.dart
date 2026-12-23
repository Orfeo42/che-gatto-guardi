import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/amount_field.dart';
import '../core/date_picker.dart';
import '../core/form_dialog.dart';
import '../core/money.dart';

Future<DogPriceInput?> showPriceForm(
  BuildContext context, {
  required List<Service> services,
  required String currency,
}) {
  return showDialog<DogPriceInput>(
    context: context,
    builder: (context) =>
        _PriceFormDialog(services: services, currency: currency),
  );
}

class _PriceFormDialog extends StatefulWidget {
  const _PriceFormDialog({required this.services, required this.currency});

  final List<Service> services;
  final String currency;

  @override
  State<_PriceFormDialog> createState() => _PriceFormDialogState();
}

class _PriceFormDialogState extends State<_PriceFormDialog> {
  final _amount = TextEditingController();
  final _validFrom = TextEditingController();
  Service? _service;
  DateTime? _date;

  @override
  void dispose() {
    _amount.dispose();
    _validFrom.dispose();
    super.dispose();
  }

  Future<void> _pickDate(AppLocalizations l10n) async {
    final picked = await pickDate(context, _date ?? DateTime.now());
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _date = picked;
      _validFrom.text = formatDisplayDate(
        Localizations.localeOf(context).toString(),
        formatApiDate(picked),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.services.isEmpty) {
      return FormDialog(
        title: l10n.priceNew,
        canSave: false,
        onSave: () {},
        fields: [Text(l10n.priceNoServices)],
      );
    }
    final locale = Localizations.localeOf(context).toString();
    final service = _service;
    return FormDialog(
      title: l10n.priceNew,
      onSave: () => Navigator.pop(
        context,
        DogPriceInput(
          serviceId: _service!.id,
          price: Money(
            amountMinor: parseAmountMinor(_amount.text)!,
            currency: widget.currency,
          ),
          validFrom: formatApiDate(_date!),
        ),
      ),
      fields: [
        DropdownButtonFormField<Service>(
          initialValue: _service,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.priceService),
          items: [
            for (final service in widget.services)
              DropdownMenuItem(value: service, child: Text(service.name)),
          ],
          onChanged: (value) => setState(() => _service = value),
          validator: (value) => value == null ? l10n.errorRequired : null,
        ),
        AmountField(
          controller: _amount,
          label: l10n.priceAmount,
          unit: service == null
              ? null
              : l10n.pricePerUnit(
                  service.pricing.name,
                  currencySymbol(locale, widget.currency),
                ),
          hint: service == null
              ? null
              : formatAmountInput(locale, service.defaultPrice.amountMinor),
          required: true,
        ),
        TextFormField(
          controller: _validFrom,
          readOnly: true,
          decoration: InputDecoration(
            labelText: l10n.priceValidFrom,
            suffixIcon: const Icon(Icons.calendar_today),
          ),
          onTap: () => _pickDate(l10n),
          validator: (value) => _date == null ? l10n.errorRequired : null,
        ),
      ],
    );
  }
}
