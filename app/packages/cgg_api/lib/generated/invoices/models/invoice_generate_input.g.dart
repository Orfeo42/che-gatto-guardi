// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice_generate_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvoiceGenerateInput _$InvoiceGenerateInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['customer_id', 'period_from', 'period_to'],
    disallowNullValues: const ['customer_id', 'period_from', 'period_to'],
  );
  return InvoiceGenerateInput(
    customerId: json['customer_id'] as String,
    periodFrom: json['period_from'] as String,
    periodTo: json['period_to'] as String,
    additionalProperties:
        InvoiceGenerateInput._extras(json, 'additionalProperties') == null
        ? const {}
        : InvoiceGenerateInput._readExtras(
            InvoiceGenerateInput._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$InvoiceGenerateInputToJson(
  InvoiceGenerateInput instance,
) => <String, dynamic>{
  'customer_id': instance.customerId,
  'period_from': instance.periodFrom,
  'period_to': instance.periodTo,
};
