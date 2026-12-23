import 'package:cgg_api/generated/exports.dart';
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

extension ProblemCodeMessage on ProblemCode {
  String message(AppLocalizations l10n) => switch (this) {
    ProblemCode.notFound => l10n.problemNotFound,
    ProblemCode.alreadyExists => l10n.problemAlreadyExists,
    ProblemCode.stillReferenced => l10n.problemStillReferenced,
    ProblemCode.invalid => l10n.problemInvalid,
    ProblemCode.invalidPeriod => l10n.problemInvalidPeriod,
    ProblemCode.nothingToBill => l10n.problemNothingToBill,
    ProblemCode.priceMissing => l10n.problemPriceMissing,
    ProblemCode.currencyMismatch => l10n.problemCurrencyMismatch,
    ProblemCode.discountExceedsAmount => l10n.problemDiscountExceedsAmount,
    ProblemCode.discountReasonWithoutDiscount =>
      l10n.problemDiscountReasonWithoutDiscount,
    ProblemCode.invoiceNotDraft => l10n.problemInvoiceNotDraft,
    ProblemCode.invoiceNotSent => l10n.problemInvoiceNotSent,
    ProblemCode.lastInvoiceRow => l10n.problemLastInvoiceRow,
    ProblemCode.appointmentNotScheduled => l10n.problemAppointmentNotScheduled,
    ProblemCode.appointmentNotStarted => l10n.problemAppointmentNotStarted,
    ProblemCode.appointmentAlreadyScheduled =>
      l10n.problemAppointmentAlreadyScheduled,
    ProblemCode.appointmentInvoiced => l10n.problemAppointmentInvoiced,
    ProblemCode.duplicateDog => l10n.problemDuplicateDog,
    ProblemCode.duplicateStopOrder => l10n.problemDuplicateStopOrder,
    ProblemCode.addressAmbiguous => l10n.problemAddressAmbiguous,
    ProblemCode.addressNotOfCustomer => l10n.problemAddressNotOfCustomer,
    ProblemCode.noDefaultAddress => l10n.problemNoDefaultAddress,
    ProblemCode.defaultAddressInUse => l10n.problemDefaultAddressInUse,
    ProblemCode.defaultAddressRequired => l10n.problemDefaultAddressRequired,
    ProblemCode.invalidUpload => l10n.problemInvalidUpload,
    ProblemCode.payloadTooLarge => l10n.problemPayloadTooLarge,
    ProblemCode.unsupportedMediaType => l10n.problemUnsupportedMediaType,
    ProblemCode.storageUnavailable => l10n.problemStorageUnavailable,
    ProblemCode.photoChanging => l10n.problemPhotoChanging,
    ProblemCode.validationFailed => l10n.problemValidationFailed,
    ProblemCode.internal => l10n.problemInternal,
  };
}

void showFailure(
  BuildContext context,
  ApiFailure failure, {
  ProblemCode? code,
}) {
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(code?.message(l10n) ?? failure.message(l10n))),
  );
}
