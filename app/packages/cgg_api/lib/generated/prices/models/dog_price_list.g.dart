// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_price_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogPriceList _$DogPriceListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return DogPriceList(
    items: (json['items'] as List<dynamic>)
        .map((e) => DogPrice.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: DogPriceList._read_total(json['total']),
    additionalProperties:
        DogPriceList._extras(json, 'additionalProperties') == null
        ? const {}
        : DogPriceList._readExtras(
            DogPriceList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DogPriceListToJson(DogPriceList instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'total': ?DogPriceList._write_total(instance.total),
    };
