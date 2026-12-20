// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'new_address.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NewAddress _$NewAddressFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['label', 'street', 'city', 'zip'],
    disallowNullValues: const ['label', 'street', 'city', 'zip'],
  );
  return NewAddress(
    label: json['label'] as String,
    street: json['street'] as String,
    city: json['city'] as String,
    zip: json['zip'] as String,
    notes: json['notes'] as String?,
    additionalProperties:
        NewAddress._extras(json, 'additionalProperties') == null
        ? const {}
        : NewAddress._readExtras(
            NewAddress._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$NewAddressToJson(NewAddress instance) =>
    <String, dynamic>{
      'label': instance.label,
      'street': instance.street,
      'city': instance.city,
      'zip': instance.zip,
      'notes': ?instance.notes,
    };
