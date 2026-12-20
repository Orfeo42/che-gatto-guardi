import 'package:cgg_api/generated/exports.dart';

import '../../l10n/app_localizations.dart';

extension ServicePricingLabel on ServicePricing {
  String label(AppLocalizations l10n) => switch (this) {
    ServicePricing.unit => l10n.pricingUnit,
    ServicePricing.hourly => l10n.pricingHourly,
    ServicePricing.daily => l10n.pricingDaily,
  };

  String info(AppLocalizations l10n, {int? stepMinutes}) => switch (this) {
    ServicePricing.unit => l10n.pricingUnitInfo,
    ServicePricing.hourly =>
      stepMinutes == null
          ? l10n.pricingHourlyInfoNoStep
          : l10n.pricingHourlyInfo(stepMinutes),
    ServicePricing.daily => l10n.pricingDailyInfo,
  };
}
