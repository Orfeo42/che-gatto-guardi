// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Customer _$CustomerFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['id', 'name', 'phone', 'email', 'notes'],
    disallowNullValues: const ['id', 'name'],
  );
  return Customer(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    notes: json['notes'] as String?,
    additionalProperties: Customer._extras(json, 'additionalProperties') == null
        ? const {}
        : Customer._readExtras(Customer._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$CustomerToJson(Customer instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'phone': instance.phone,
  'email': instance.email,
  'notes': instance.notes,
};
