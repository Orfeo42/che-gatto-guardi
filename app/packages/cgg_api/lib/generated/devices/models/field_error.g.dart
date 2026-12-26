// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'field_error.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FieldError _$FieldErrorFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['field', 'message'],
    disallowNullValues: const ['field', 'message'],
  );
  return FieldError(
    field: json['field'] as String,
    message: json['message'] as String,
    additionalProperties:
        FieldError._extras(json, 'additionalProperties') == null
        ? const {}
        : FieldError._readExtras(
            FieldError._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$FieldErrorToJson(FieldError instance) =>
    <String, dynamic>{'field': instance.field, 'message': instance.message};
