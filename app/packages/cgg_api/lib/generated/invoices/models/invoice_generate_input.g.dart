// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invoice_generate_input.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InvoiceGenerateInput _$InvoiceGenerateInputFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['customer_id', 'appointment_ids', 'expected_total'],
    disallowNullValues: const [
      'customer_id',
      'appointment_ids',
      'expected_total',
    ],
  );
  return InvoiceGenerateInput(
    customerId: json['customer_id'] as String,
    appointmentIds: (json['appointment_ids'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    expectedTotal: Money.fromJson(
      json['expected_total'] as Map<String, dynamic>,
    ),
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
  'expected_total': instance.expectedTotal.toJson(),
};
