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
      'dog_name',
      'customer_id',
      'customer_name',
      'address',
      'stop_order',
      'price',
      'price_source',
      'pricing',
      'discount',
    ],
    disallowNullValues: const [
      'dog_id',
      'dog_name',
      'customer_id',
      'customer_name',
      'address',
      'stop_order',
      'price',
      'price_source',
      'pricing',
      'discount',
    ],
  );
  return AppointmentDog(
    dogId: json['dog_id'] as String,
    dogName: json['dog_name'] as String,
    customerId: json['customer_id'] as String,
    customerName: json['customer_name'] as String,
    address: CustomerAddress.fromJson(json['address'] as Map<String, dynamic>),
    stopOrder: AppointmentDog._read_stopOrder(json['stop_order']),
    price: Money.fromJson(json['price'] as Map<String, dynamic>),
    priceSource: AppointmentDog._read_priceSource(json['price_source']),
    pricing: AppointmentDog._read_pricing(json['pricing']),
    discount: Money.fromJson(json['discount'] as Map<String, dynamic>),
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
      'dog_name': instance.dogName,
      'customer_id': instance.customerId,
      'customer_name': instance.customerName,
      'address': instance.address.toJson(),
      'stop_order': ?AppointmentDog._write_stopOrder(instance.stopOrder),
      'price': instance.price.toJson(),
      'price_source': ?AppointmentDog._write_priceSource(instance.priceSource),
      'pricing': ?AppointmentDog._write_pricing(instance.pricing),
      'discount': instance.discount.toJson(),
    };
