// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DogInput _$DogInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['name'],
    disallowNullValues: const ['name'],
  );
  return DogInput(
    name: json['name'] as String,
    breed: json['breed'] as String?,
    notes: json['notes'] as String?,
    additionalProperties: DogInput._extras(json, 'additionalProperties') == null
        ? const {}
        : DogInput._readExtras(DogInput._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$DogInputToJson(DogInput instance) => <String, dynamic>{
  'name': instance.name,
  'breed': ?instance.breed,
  'notes': ?instance.notes,
};
