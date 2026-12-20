// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_price.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogPrice _$DogPriceFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['id', 'dog_id', 'service_id', 'price', 'valid_from'],
    disallowNullValues: const [
      'id',
      'dog_id',
      'service_id',
      'price',
      'valid_from',
    ],
  );
  return DogPrice(
    id: json['id'] as String,
    dogId: json['dog_id'] as String,
    serviceId: json['service_id'] as String,
    price: Money.fromJson(json['price'] as Map<String, dynamic>),
    validFrom: json['valid_from'] as String,
    additionalProperties: DogPrice._extras(json, 'additionalProperties') == null
        ? const {}
        : DogPrice._readExtras(DogPrice._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$DogPriceToJson(DogPrice instance) => <String, dynamic>{
  'id': instance.id,
  'dog_id': instance.dogId,
  'service_id': instance.serviceId,
  'price': instance.price.toJson(),
  'valid_from': instance.validFrom,
};
