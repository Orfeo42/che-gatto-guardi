// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Service _$ServiceFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['id', 'name', 'unit', 'billing_step_minutes'],
    disallowNullValues: const ['id', 'name', 'unit', 'billing_step_minutes'],
  );
  return Service(
    id: json['id'] as String,
    name: json['name'] as String,
    unit: Service._read_unit(json['unit']),
    billingStepMinutes: Service._read_billingStepMinutes(
      json['billing_step_minutes'],
    ),
    additionalProperties: Service._extras(json, 'additionalProperties') == null
        ? const {}
        : Service._readExtras(Service._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$ServiceToJson(Service instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'unit': ?Service._write_unit(instance.unit),
  'billing_step_minutes': ?Service._write_billingStepMinutes(
    instance.billingStepMinutes,
  ),
};
