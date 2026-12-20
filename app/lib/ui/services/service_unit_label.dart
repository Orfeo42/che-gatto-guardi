import 'package:cgg_api/generated/exports.dart';

import '../../l10n/app_localizations.dart';

extension ServiceUnitLabel on ServiceUnit {
  String label(AppLocalizations l10n) => switch (this) {
    ServiceUnit.visit => l10n.unitVisit,
    ServiceUnit.hour => l10n.unitHour,
    ServiceUnit.night => l10n.unitNight,
  };
}
