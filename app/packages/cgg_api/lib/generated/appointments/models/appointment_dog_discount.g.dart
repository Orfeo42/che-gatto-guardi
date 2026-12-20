// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_dog_discount.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentDogDiscount _$AppointmentDogDiscountFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['amount_minor', 'currency'],
    disallowNullValues: const ['amount_minor', 'currency'],
  );
  return AppointmentDogDiscount(
    amountMinor: AppointmentDogDiscount._read_amountMinor(json['amount_minor']),
    currency: json['currency'] as String,
    additionalProperties:
        AppointmentDogDiscount._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentDogDiscount._readExtras(
            AppointmentDogDiscount._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentDogDiscountToJson(
  AppointmentDogDiscount instance,
) => <String, dynamic>{
  'amount_minor': ?AppointmentDogDiscount._write_amountMinor(
    instance.amountMinor,
  ),
  'currency': instance.currency,
};
