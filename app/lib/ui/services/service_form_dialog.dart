import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/form_dialog.dart';
import '../core/limits.dart';
import '../core/validators.dart';
import 'service_unit_label.dart';

const int newServiceBillingStepMinutes = 15;
const int minBillingStepMinutes = 1;
const int maxBillingStepMinutes = 1440;

Future<ServiceInput?> showServiceForm(
  BuildContext context, {
  Service? service,
}) {
  return showDialog<ServiceInput>(
    context: context,
    builder: (context) => _ServiceFormDialog(service: service),
  );
}

class _ServiceFormDialog extends StatefulWidget {
  const _ServiceFormDialog({required this.service});

  final Service? service;

  @override
  State<_ServiceFormDialog> createState() => _ServiceFormDialogState();
}

class _ServiceFormDialogState extends State<_ServiceFormDialog> {
  late final _name = TextEditingController(text: widget.service?.name);
  late ServiceUnit _unit = widget.service?.unit ?? ServiceUnit.visit;
  late final _step = TextEditingController(
    text:
        '${widget.service?.billingStepMinutes ?? newServiceBillingStepMinutes}',
  );

  @override
  void dispose() {
    _name.dispose();
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormDialog(
      title: widget.service == null ? l10n.serviceNew : l10n.serviceEdit,
      onSave: () => Navigator.pop(
        context,
        ServiceInput(
          name: _name.text.trim(),
          unit: _unit,
          billingStepMinutes: _unit == ServiceUnit.hour
              ? int.parse(_step.text.trim())
              : widget.service?.billingStepMinutes ??
                    newServiceBillingStepMinutes,
        ),
      ),
      fields: [
        TextFormField(
          controller: _name,
          decoration: InputDecoration(labelText: l10n.fieldName),
          validator: (value) => validateRequired(l10n, value, maxNameLength),
        ),
        DropdownButtonFormField<ServiceUnit>(
          initialValue: _unit,
          decoration: InputDecoration(labelText: l10n.serviceUnit),
          items: [
            for (final unit in ServiceUnit.values)
              DropdownMenuItem(value: unit, child: Text(unit.label(l10n))),
          ],
          onChanged: (value) => setState(() => _unit = value ?? _unit),
        ),
        if (_unit == ServiceUnit.hour)
          TextFormField(
            controller: _step,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l10n.serviceBillingStep),
            validator: (value) {
              final step = int.tryParse((value ?? '').trim());
              return step == null ||
                      step < minBillingStepMinutes ||
                      step > maxBillingStepMinutes
                  ? l10n.errorBillingStep
                  : null;
            },
          ),
      ],
    );
  }
}
