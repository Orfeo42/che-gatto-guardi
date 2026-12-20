import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/form_dialog.dart';
import '../core/money.dart';

const int _datePickerYearsBack = 5;
const int _datePickerYearsAhead = 5;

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
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - _datePickerYearsBack),
      lastDate: DateTime(now.year + _datePickerYearsAhead),
    );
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
        TextFormField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.priceAmount(widget.currency),
          ),
          validator: (value) =>
              parseAmountMinor(value ?? '') == null ? l10n.errorAmount : null,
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
