import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../core/form_dialog.dart';
import '../core/layout.dart';
import '../core/limits.dart';
import '../core/validators.dart';
import 'pricing_info_icon.dart';
import 'service_pricing_label.dart';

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
  late ServicePricing _pricing = widget.service?.pricing ?? ServicePricing.unit;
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
          pricing: _pricing,
          billingStepMinutes: _pricing == ServicePricing.hourly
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
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<ServicePricing>(
                isExpanded: true,
                initialValue: _pricing,
                decoration: InputDecoration(labelText: l10n.servicePricing),
                items: [
                  for (final pricing in ServicePricing.values)
                    DropdownMenuItem(
                      value: pricing,
                      child: Text(pricing.label(l10n)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _pricing = value ?? _pricing),
              ),
            ),
            const SizedBox(width: gap),
            PricingInfoIcon(
              pricing: _pricing,
              stepMinutes: int.tryParse(_step.text.trim()),
            ),
          ],
        ),
        if (_pricing == ServicePricing.hourly)
          TextFormField(
            controller: _step,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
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
