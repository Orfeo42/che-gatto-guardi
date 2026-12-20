import 'package:cgg_api/generated/exports.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'service_pricing_label.dart';

class PricingInfoIcon extends StatelessWidget {
  const PricingInfoIcon({required this.pricing, this.stepMinutes, super.key});

  final ServicePricing pricing;
  final int? stepMinutes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Tooltip(
      message: pricing.info(l10n, stepMinutes: stepMinutes),
      triggerMode: TooltipTriggerMode.tap,
      child: const Icon(Icons.info_outline),
    );
  }
}
