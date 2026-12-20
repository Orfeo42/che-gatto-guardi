import 'package:cgg_api/generated/exports.dart';

import '../../l10n/app_localizations.dart';

extension AppointmentStatusLabel on AppointmentStatus {
  String label(AppLocalizations l10n) => switch (this) {
    AppointmentStatus.scheduled => l10n.statusScheduled,
    AppointmentStatus.done => l10n.statusDone,
    AppointmentStatus.cancelled => l10n.statusCancelled,
    AppointmentStatus.noShow => l10n.statusNoShow,
  };
}
