import 'package:material_ui/material_ui.dart';

import '../../data/api_exception.dart';
import '../../l10n/app_localizations.dart';

extension ApiFailureMessage on ApiFailure {
  String message(AppLocalizations l10n) => switch (this) {
    ApiFailure.validation => l10n.failureValidation,
    ApiFailure.notFound => l10n.failureNotFound,
    ApiFailure.conflict => l10n.failureConflict,
    ApiFailure.tooLarge => l10n.failureTooLarge,
    ApiFailure.unsupportedMedia => l10n.failureUnsupportedMedia,
    ApiFailure.invalid => l10n.failureInvalid,
    ApiFailure.server => l10n.failureServer,
    ApiFailure.network => l10n.failureNetwork,
  };
}

void showFailure(BuildContext context, ApiFailure failure) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(failure.message(AppLocalizations.of(context)))),
  );
}
