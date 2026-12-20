// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ServiceInput _$ServiceInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['name', 'unit'],
    disallowNullValues: const ['name', 'unit', 'billing_step_minutes'],
  );
  return ServiceInput(
    name: json['name'] as String,
    unit: ServiceInput._read_unit(json['unit']),
    billingStepMinutes:
        ServiceInput._presentValue(json, 'billing_step_minutes') == null
        ? 15
        : ServiceInput._read_billingStepMinutes(
            ServiceInput._presentValue(json, 'billing_step_minutes') as Object,
          ),
    additionalProperties:
        ServiceInput._extras(json, 'additionalProperties') == null
        ? const {}
        : ServiceInput._readExtras(
            ServiceInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ServiceInputToJson(ServiceInput instance) =>
    <String, dynamic>{
      'name': instance.name,
      'unit': ?ServiceInput._write_unit(instance.unit),
      'billing_step_minutes': ?ServiceInput._write_billingStepMinutes(
        instance.billingStepMinutes,
      ),
    };
