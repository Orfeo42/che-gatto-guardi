// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_address.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerAddress _$CustomerAddressFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'id',
      'customer_id',
      'label',
      'street',
      'city',
      'zip',
      'notes',
      'is_default',
    ],
    disallowNullValues: const [
      'id',
      'customer_id',
      'label',
      'street',
      'city',
      'zip',
      'is_default',
    ],
  );
  return CustomerAddress(
    id: json['id'] as String,
    customerId: json['customer_id'] as String,
    label: json['label'] as String,
    street: json['street'] as String,
    city: json['city'] as String,
    zip: json['zip'] as String,
    notes: json['notes'] as String?,
    isDefault: json['is_default'] as bool,
    additionalProperties:
        CustomerAddress._extras(json, 'additionalProperties') == null
        ? const {}
        : CustomerAddress._readExtras(
            CustomerAddress._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CustomerAddressToJson(CustomerAddress instance) =>
    <String, dynamic>{
      'id': instance.id,
      'customer_id': instance.customerId,
      'label': instance.label,
      'street': instance.street,
      'city': instance.city,
      'zip': instance.zip,
      'notes': instance.notes,
      'is_default': instance.isDefault,
    };
