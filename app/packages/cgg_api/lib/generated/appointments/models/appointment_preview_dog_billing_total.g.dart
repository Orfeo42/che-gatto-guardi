// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview_dog_billing_total.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreviewDogBillingTotal _$AppointmentPreviewDogBillingTotalFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return AppointmentPreviewDogBillingTotal(
    amountMinor: AppointmentPreviewDogBillingTotal._read_amountMinor(
      json['amount_minor'],
    ),
    currency: json['currency'] as String,
    additionalProperties:
        AppointmentPreviewDogBillingTotal._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : AppointmentPreviewDogBillingTotal._readExtras(
            AppointmentPreviewDogBillingTotal._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewDogBillingTotalToJson(
  AppointmentPreviewDogBillingTotal instance,
) => <String, dynamic>{
  'amount_minor': ?AppointmentPreviewDogBillingTotal._write_amountMinor(
    instance.amountMinor,
  ),
  'currency': instance.currency,
};
