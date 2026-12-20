// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customer_address_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomerAddressInput _$CustomerAddressInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['label', 'street', 'city', 'zip'],
    disallowNullValues: const ['label', 'street', 'city', 'zip', 'is_default'],
  );
  return CustomerAddressInput(
    label: json['label'] as String,
    street: json['street'] as String,
    city: json['city'] as String,
    zip: json['zip'] as String,
    notes: json['notes'] as String?,
    isDefault: CustomerAddressInput._presentValue(json, 'is_default') == null
        ? false
        : CustomerAddressInput._read_isDefault(
            CustomerAddressInput._presentValue(json, 'is_default') as Object,
          ),
    additionalProperties:
        CustomerAddressInput._extras(json, 'additionalProperties') == null
        ? const {}
        : CustomerAddressInput._readExtras(
            CustomerAddressInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$CustomerAddressInputToJson(
  CustomerAddressInput instance,
) => <String, dynamic>{
  'label': instance.label,
  'street': instance.street,
  'city': instance.city,
  'zip': instance.zip,
  'notes': ?instance.notes,
  'is_default': ?CustomerAddressInput._write_isDefault(instance.isDefault),
};
