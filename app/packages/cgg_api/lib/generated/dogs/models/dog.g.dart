// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dog.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Dog _$DogFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'id',
      'customer_id',
      'name',
      'breed',
      'notes',
      'photo_url',
    ],
    disallowNullValues: const ['id', 'customer_id', 'name'],
  );
  return Dog(
    id: json['id'] as String,
    customerId: json['customer_id'] as String,
    name: json['name'] as String,
    breed: json['breed'] as String?,
    notes: json['notes'] as String?,
    photoUrl: json['photo_url'] as String?,
    additionalProperties: Dog._extras(json, 'additionalProperties') == null
        ? const {}
        : Dog._readExtras(Dog._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$DogToJson(Dog instance) => <String, dynamic>{
  'id': instance.id,
  'customer_id': instance.customerId,
  'name': instance.name,
  'breed': instance.breed,
  'notes': instance.notes,
  'photo_url': instance.photoUrl,
};
