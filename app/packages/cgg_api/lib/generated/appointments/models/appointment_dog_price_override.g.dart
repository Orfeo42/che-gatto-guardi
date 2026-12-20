// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_dog_price_override.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentDogPriceOverride _$AppointmentDogPriceOverrideFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return AppointmentDogPriceOverride(
    amountMinor: AppointmentDogPriceOverride._read_amountMinor(
      json['amount_minor'],
    ),
    currency: json['currency'] as String,
    additionalProperties:
        AppointmentDogPriceOverride._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : AppointmentDogPriceOverride._readExtras(
            AppointmentDogPriceOverride._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentDogPriceOverrideToJson(
  AppointmentDogPriceOverride instance,
) => <String, dynamic>{
  'amount_minor': ?AppointmentDogPriceOverride._write_amountMinor(
    instance.amountMinor,
  ),
  'currency': instance.currency,
};
