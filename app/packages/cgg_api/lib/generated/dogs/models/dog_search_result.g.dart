// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_search_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogSearchResult _$DogSearchResultFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['dog', 'customer_name'],
    disallowNullValues: const ['dog', 'customer_name'],
  );
  return DogSearchResult(
    dog: Dog.fromJson(json['dog'] as Map<String, dynamic>),
    customerName: json['customer_name'] as String,
    additionalProperties:
        DogSearchResult._extras(json, 'additionalProperties') == null
        ? const {}
        : DogSearchResult._readExtras(
            DogSearchResult._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DogSearchResultToJson(DogSearchResult instance) =>
    <String, dynamic>{
      'dog': instance.dog.toJson(),
      'customer_name': instance.customerName,
    };
