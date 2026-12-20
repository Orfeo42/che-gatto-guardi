// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'appointment_dog_input_new_address.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppointmentDogInputNewAddress _$AppointmentDogInputNewAddressFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['label', 'street', 'city', 'zip'],
    disallowNullValues: const ['label', 'street', 'city', 'zip'],
  );
  return AppointmentDogInputNewAddress(
    label: json['label'] as String,
    street: json['street'] as String,
    city: json['city'] as String,
    zip: json['zip'] as String,
    notes: json['notes'] as String?,
    additionalProperties:
        AppointmentDogInputNewAddress._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : AppointmentDogInputNewAddress._readExtras(
            AppointmentDogInputNewAddress._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AppointmentDogInputNewAddressToJson(
  AppointmentDogInputNewAddress instance,
) => <String, dynamic>{
  'label': instance.label,
  'street': instance.street,
  'city': instance.city,
  'zip': instance.zip,
  'notes': ?instance.notes,
};
