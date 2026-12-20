// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_price_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogPriceInput _$DogPriceInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['service_id', 'price', 'valid_from'],
    disallowNullValues: const ['service_id', 'price', 'valid_from'],
  );
  return DogPriceInput(
    serviceId: json['service_id'] as String,
    price: Money.fromJson(json['price'] as Map<String, dynamic>),
    validFrom: json['valid_from'] as String,
    additionalProperties:
        DogPriceInput._extras(json, 'additionalProperties') == null
        ? const {}
        : DogPriceInput._readExtras(
            DogPriceInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DogPriceInputToJson(DogPriceInput instance) =>
    <String, dynamic>{
      'service_id': instance.serviceId,
      'price': instance.price.toJson(),
      'valid_from': instance.validFrom,
    };
