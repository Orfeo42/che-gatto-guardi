// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ServiceInput _$ServiceInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'name',
      'pricing',
      'billing_step_minutes',
      'default_price',
    ],
    disallowNullValues: const [
      'name',
      'pricing',
      'billing_step_minutes',
      'default_price',
    ],
  );
  return ServiceInput(
    name: json['name'] as String,
    pricing: ServiceInput._read_pricing(json['pricing']),
    billingStepMinutes: ServiceInput._read_billingStepMinutes(
      json['billing_step_minutes'],
    ),
    defaultPrice: Money.fromJson(json['default_price'] as Map<String, dynamic>),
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
      'pricing': ?ServiceInput._write_pricing(instance.pricing),
      'billing_step_minutes': ?ServiceInput._write_billingStepMinutes(
        instance.billingStepMinutes,
      ),
      'default_price': instance.defaultPrice.toJson(),
    };
