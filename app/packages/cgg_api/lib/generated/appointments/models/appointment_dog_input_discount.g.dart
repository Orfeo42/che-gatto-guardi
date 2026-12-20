// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_dog_input_discount.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentDogInputDiscount _$AppointmentDogInputDiscountFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return AppointmentDogInputDiscount(
    amountMinor: AppointmentDogInputDiscount._read_amountMinor(
      json['amount_minor'],
    ),
    currency: json['currency'] as String,
    additionalProperties:
        AppointmentDogInputDiscount._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : AppointmentDogInputDiscount._readExtras(
            AppointmentDogInputDiscount._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentDogInputDiscountToJson(
  AppointmentDogInputDiscount instance,
) => <String, dynamic>{
  'amount_minor': ?AppointmentDogInputDiscount._write_amountMinor(
    instance.amountMinor,
  ),
  'currency': instance.currency,
};
