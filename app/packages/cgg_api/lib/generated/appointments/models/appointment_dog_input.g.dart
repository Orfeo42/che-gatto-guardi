// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_dog_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentDogInput _$AppointmentDogInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['dog_id', 'stop_order'],
    disallowNullValues: const ['dog_id', 'stop_order'],
  );
  return AppointmentDogInput(
    dogId: json['dog_id'] as String,
    stopOrder: AppointmentDogInput._read_stopOrder(json['stop_order']),
    addressId: json['address_id'] as String?,
    newAddress: json['new_address'] == null
        ? null
        : AppointmentDogInputNewAddress.fromJson(
            json['new_address'] as Map<String, dynamic>,
          ),
    priceOverride: json['price_override'] == null
        ? null
        : AppointmentDogInputPriceOverride.fromJson(
            json['price_override'] as Map<String, dynamic>,
          ),
    discount: json['discount'] == null
        ? null
        : AppointmentDogInputDiscount.fromJson(
            json['discount'] as Map<String, dynamic>,
          ),
    additionalProperties:
        AppointmentDogInput._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentDogInput._readExtras(
            AppointmentDogInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentDogInputToJson(
  AppointmentDogInput instance,
) => <String, dynamic>{
  'dog_id': instance.dogId,
  'stop_order': ?AppointmentDogInput._write_stopOrder(instance.stopOrder),
  'address_id': ?instance.addressId,
  'new_address': ?instance.newAddress?.toJson(),
  'price_override': ?instance.priceOverride?.toJson(),
  'discount': ?instance.discount?.toJson(),
};
