// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice_generate_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvoiceGenerateInput _$InvoiceGenerateInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['customer_id', 'appointment_ids'],
    disallowNullValues: const ['customer_id', 'appointment_ids'],
  );
  return InvoiceGenerateInput(
    customerId: json['customer_id'] as String,
    appointmentIds: (json['appointment_ids'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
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
  'appointment_ids': instance.appointmentIds,
};
