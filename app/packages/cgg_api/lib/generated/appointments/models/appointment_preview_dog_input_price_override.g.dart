// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_preview_dog_input_price_override.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentPreviewDogInputPriceOverride
_$AppointmentPreviewDogInputPriceOverrideFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return AppointmentPreviewDogInputPriceOverride(
    amountMinor: AppointmentPreviewDogInputPriceOverride._read_amountMinor(
      json['amount_minor'],
    ),
    currency: json['currency'] as String,
    additionalProperties:
        AppointmentPreviewDogInputPriceOverride._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : AppointmentPreviewDogInputPriceOverride._readExtras(
            AppointmentPreviewDogInputPriceOverride._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$AppointmentPreviewDogInputPriceOverrideToJson(
  AppointmentPreviewDogInputPriceOverride instance,
) => <String, dynamic>{
  'amount_minor': ?AppointmentPreviewDogInputPriceOverride._write_amountMinor(
    instance.amountMinor,
  ),
  'currency': instance.currency,
};
