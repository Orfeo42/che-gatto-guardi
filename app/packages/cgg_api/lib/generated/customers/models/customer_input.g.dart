// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerInput _$CustomerInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['name'],
    disallowNullValues: const ['name'],
  );
  return CustomerInput(
    name: json['name'] as String,
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    notes: json['notes'] as String?,
    additionalProperties:
        CustomerInput._extras(json, 'additionalProperties') == null
        ? const {}
        : CustomerInput._readExtras(
            CustomerInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CustomerInputToJson(CustomerInput instance) =>
    <String, dynamic>{
      'name': instance.name,
      'phone': ?instance.phone,
      'email': ?instance.email,
      'notes': ?instance.notes,
    };
