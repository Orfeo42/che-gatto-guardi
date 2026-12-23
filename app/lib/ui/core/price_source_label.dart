import 'package:cgg_api/generated/exports.dart';

import '../../l10n/app_localizations.dart';

extension PriceSourceLabel on PriceSource {
  String label(AppLocalizations l10n) => switch (this) {
    PriceSource.override => l10n.priceSourceOverride,
    PriceSource.list => l10n.priceSourceList,
    PriceSource.default2 => l10n.priceSourceDefault,
  };
}
