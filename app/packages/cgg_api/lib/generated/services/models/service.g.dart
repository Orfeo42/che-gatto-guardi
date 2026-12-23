// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Service _$ServiceFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'id',
      'name',
      'pricing',
      'billing_step_minutes',
      'default_price',
    ],
    disallowNullValues: const [
      'id',
      'name',
      'pricing',
      'billing_step_minutes',
      'default_price',
    ],
  );
  return Service(
    id: json['id'] as String,
    name: json['name'] as String,
    pricing: Service._read_pricing(json['pricing']),
    billingStepMinutes: Service._read_billingStepMinutes(
      json['billing_step_minutes'],
    ),
    defaultPrice: Money.fromJson(json['default_price'] as Map<String, dynamic>),
    additionalProperties: Service._extras(json, 'additionalProperties') == null
        ? const {}
        : Service._readExtras(Service._extras(json, 'additionalProperties')),
  );
}

Map<String, dynamic> _$ServiceToJson(Service instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'pricing': ?Service._write_pricing(instance.pricing),
  'billing_step_minutes': ?Service._write_billingStepMinutes(
    instance.billingStepMinutes,
  ),
  'default_price': instance.defaultPrice.toJson(),
};
