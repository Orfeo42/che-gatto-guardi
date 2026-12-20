// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_dog_input_price_override.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentDogInputPriceOverride _$AppointmentDogInputPriceOverrideFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return AppointmentDogInputPriceOverride(
    amountMinor: AppointmentDogInputPriceOverride._read_amountMinor(
      json['amount_minor'],
    ),
    currency: json['currency'] as String,
    additionalProperties:
        AppointmentDogInputPriceOverride._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : AppointmentDogInputPriceOverride._readExtras(
            AppointmentDogInputPriceOverride._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$AppointmentDogInputPriceOverrideToJson(
  AppointmentDogInputPriceOverride instance,
) => <String, dynamic>{
  'amount_minor': ?AppointmentDogInputPriceOverride._write_amountMinor(
    instance.amountMinor,
  ),
  'currency': instance.currency,
};
