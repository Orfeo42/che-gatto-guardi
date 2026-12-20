// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogList _$DogListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return DogList(
    items: (json['items'] as List<dynamic>)
        .map((e) => Dog.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: DogList._read_total(json['total']),
    additionalProperties: DogList._extras(json, 'additionalProperties') == null
        ? const {}
        : DogList._readExtras(DogList._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$DogListToJson(DogList instance) => <String, dynamic>{
  'items': instance.items.map((e) => e.toJson()).toList(),
  'total': ?DogList._write_total(instance.total),
};
