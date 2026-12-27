// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_search_list.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogSearchList _$DogSearchListFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['items', 'total'],
    disallowNullValues: const ['items', 'total'],
  );
  return DogSearchList(
    items: (json['items'] as List<dynamic>)
        .map((e) => DogSearchResult.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: DogSearchList._read_total(json['total']),
    additionalProperties:
        DogSearchList._extras(json, 'additionalProperties') == null
        ? const {}
        : DogSearchList._readExtras(
            DogSearchList._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DogSearchListToJson(DogSearchList instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'total': ?DogSearchList._write_total(instance.total),
    };
