// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_dog.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentDog _$AppointmentDogFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'dog_id',
      'address',
      'stop_order',
      'price_override',
      'discount',
    ],
    disallowNullValues: const ['dog_id', 'address', 'stop_order'],
  );
  return AppointmentDog(
    dogId: json['dog_id'] as String,
    address: CustomerAddress.fromJson(json['address'] as Map<String, dynamic>),
    stopOrder: AppointmentDog._read_stopOrder(json['stop_order']),
    priceOverride: json['price_override'] == null
        ? null
        : AppointmentDogPriceOverride.fromJson(
            json['price_override'] as Map<String, dynamic>,
          ),
    discount: json['discount'] == null
        ? null
        : AppointmentDogDiscount.fromJson(
            json['discount'] as Map<String, dynamic>,
          ),
    additionalProperties:
        AppointmentDog._extras(json, 'additionalProperties') == null
        ? const {}
        : AppointmentDog._readExtras(
            AppointmentDog._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentDogToJson(AppointmentDog instance) =>
    <String, dynamic>{
      'dog_id': instance.dogId,
      'address': instance.address.toJson(),
      'stop_order': ?AppointmentDog._write_stopOrder(instance.stopOrder),
      'price_override': instance.priceOverride?.toJson(),
      'discount': instance.discount?.toJson(),
    };
